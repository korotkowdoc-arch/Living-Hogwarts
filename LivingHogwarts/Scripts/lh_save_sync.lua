-- Exact-byte checkpoint association. Fingerprints only select a filename:
-- the full original bytes are compared before any profile can be restored.
local M={}
local MAX_SAVE=32*1024*1024
local MAX_TOTAL=64*1024*1024
local MAX_PROFILE=8*1024*1024
local function absolute(p)
  return type(p)=='string' and (p:match('^%a:[/\\]') or p:sub(1,1)=='/') and not p:find('[%z\r\n]')
end
local function read(path,limit)
  local f,err,code=io.open(path,'rb')
  if not f then if code==2 then return false,err end; return nil,err end
  local size=f:seek('end')
  if not size or size>limit or not f:seek('set',0) then f:close(); return nil,'file exceeds limit or cannot seek' end
  local bytes=f:read('*a'); f:close()
  if not bytes or #bytes~=size then return nil,'file changed during read' end
  return bytes
end
-- Explicit paths are discovered at installation or supplied by the author.
-- Never resolve an arbitrary native slot string as a filesystem path.
function M.config(cfg)
  if type(cfg)~='table' or type(cfg.profile_path)=='string' and cfg.profile_path~='' or not absolute(cfg.native_checkpoint_dir) or type(cfg.native_save_files)~='table' or #cfg.native_save_files<1 or #cfg.native_save_files>16 then return nil end
  local list,seen={},{}
  for _,v in ipairs(cfg.native_save_files) do
    local p=type(v)=='table' and v.path
    local slot=type(v)=='table' and v.slot
    local index=type(v)=='table' and v.index
    if not absolute(p) or not p:lower():match('%.sav$') or type(slot)~='string' or not slot:match('^[%w_%-]+$') or #slot>80 or (index~=nil and (type(index)~='number' or index~=math.floor(index) or index<0)) or seen[p:lower()] or seen['slot:'..slot:lower()] then return nil end
    seen[p:lower()]=true; seen['slot:'..slot:lower()]=true
    list[#list+1]={path=p,slot=slot,index=index}
  end
  return {dir=cfg.native_checkpoint_dir,files=list}
end
function M.new(cfg) return {cfg=M.config(cfg),serial=0} end
function M.enabled(m) return m.cfg~=nil end
local function fingerprint(bytes)
  local a,b=0,0
  -- Bounded sampling for fast file-name lookup, NOT an authenticity check.
  local stride=math.max(1,math.floor(#bytes/4096))
  for i=1,#bytes,stride do local n=bytes:byte(i); a=(a*131+n)%2147483647; b=(b*257+n)%2147483629 end
  return tostring(#bytes)..'-'..a..'-'..b
end
local function path_for(m,v,bytes)
  return m.cfg.dir..'/'..v.slot..'-'..fingerprint(bytes)..'.lhc'
end
local function snapshot(m)
  local out,total={},0
  for i,v in ipairs(m.cfg.files) do
    local data,err=read(v.path,MAX_SAVE)
    if data==nil then return nil,err end
    if data then total=total+#data end
    if total>MAX_TOTAL then return nil,'save snapshot exceeds memory budget' end
    out[i]=data
  end
  return out
end
local function unpack_checkpoint(data,bytes)
  if type(data)~='string' then return nil,'checkpoint unavailable' end
  local n,p=data:match('^LHC1\t(%d+)\t(%d+)\n')
  n,p=tonumber(n),tonumber(p)
  if n~=#bytes or not p or p<1 or p>MAX_PROFILE then return nil,'checkpoint header mismatch' end
  local start=assert(data:find('\n',1,true))+1
  if #data~=start-1+n+p or data:sub(start,start+n-1)~=bytes then return nil,'exact save bytes do not match' end
  return data:sub(start+n)
end
local function publish(m,v,bytes,profile)
  local path=path_for(m,v,bytes)
  local existing=read(path,MAX_SAVE+MAX_PROFILE+128)
  if existing~=false then
    if existing and unpack_checkpoint(existing,bytes)==profile then return true,'identical checkpoint' end
    return false,'checkpoint collision or existing different history; not overwritten'
  end
  m.serial=m.serial+1
  local temp=path..'.stage-'..os.time()..'-'..m.serial
  if read(temp,1)~=false then return false,'staging path unavailable' end
  local f,err=io.open(temp,'wb'); if not f then return false,err end
  local ok=f:write('LHC1\t',#bytes,'\t',#profile,'\n',bytes,profile)
  local closed=f:close()
  if not ok or not closed then os.remove(temp); return false,'checkpoint write failed' end
  local check=read(temp,MAX_SAVE+MAX_PROFILE+128)
  if not check or unpack_checkpoint(check,bytes)~=profile or read(v.path,MAX_SAVE)~=bytes or read(path,1)~=false then os.remove(temp); return false,'checkpoint or source changed' end
  -- On Windows rename cannot replace an existing destination; check again first.
  local renamed,why=os.rename(temp,path)
  if not renamed then os.remove(temp); return false,why end
  return true,'checkpoint saved'
end
function M.pre_save(m,profile,wall)
  if not m.cfg or m.load or m.saving or type(profile)~='string' or #profile>MAX_PROFILE then return false,'save unavailable' end
  local before,err=snapshot(m)
  if not before then return false,err end
  m.saving={before=before,profile=profile,wall=wall}
  return true
end
function M.post_save(m,wall)
  local s=m.saving; m.saving=nil
  if not s or m.load or wall<s.wall or wall-s.wall>120 then return false,'unmatched save callback' end
  local after,err=snapshot(m); if not after then return false,err end
  local changed
  for i,bytes in ipairs(after) do
    if bytes~=s.before[i] then
      if changed or not bytes or #bytes==0 then return false,'ambiguous or removed save' end
      changed=i
    end
  end
  if not changed then return false,'no synchronously changed mapped save' end
  return publish(m,m.cfg.files[changed],after[changed],s.profile)
end
function M.begin_load(m,slot,index,wall)
  m.parked=nil
  if not m.cfg then return false end
  m.saving=nil
  m.load={wall=wall,slot=slot,index=index,confirmed=false,status='unmapped'}
  if type(slot)~='string' or type(index)~='number' then return false end
  for _,v in ipairs(m.cfg.files) do
    if (slot==v.slot or slot==v.slot..'.sav') and (v.index==nil or index==v.index) then
      local bytes=read(v.path,MAX_SAVE)
      if not bytes or #bytes==0 then m.load.status='unreadable'; return false end
      m.load.file=v; m.load.bytes=bytes
      local data,err=read(path_for(m,v,bytes),MAX_SAVE+MAX_PROFILE+128)
      if data==false then m.load.status='new'; return true end
      if data==nil then m.load.status='unreadable'; return false end
      local profile=unpack_checkpoint(data,bytes)
      if not profile then m.load.status='mismatch'; return false end
      m.load.profile=profile; m.load.status='matched'; return true
    end
  end
  return false
end
function M.unknown_load(m,wall)
  m.parked=nil
  if m.cfg and not m.load then M.begin_load(m,nil,nil,wall) end
end
function M.confirm_load(m)
  if m.load then m.load.confirmed=true end
end
function M.confirm_player(m)
  if m.load then m.load.player_confirmed=true end
end
function M.cancel_save(m) m.saving=nil end
function M.park(m,store,identity,clock,wall)
  if not m.cfg or m.guard~=true or m.load or m.parked or not store or store.path or store.locked or not identity or not clock or type(clock.stamp)~='number' then return false end
  m.parked={store=store,name=identity.name,house=identity.house,stamp=math.max(clock.stamp,store.last or -1),wall=wall}
  return true
end
function M.resume(m,identity,clock,wall)
  local p=m.parked
  if not p or m.load then return nil end
  if wall<p.wall or wall-p.wall>120 then m.parked=nil; return nil,'expired' end
  if not identity or not clock then return nil end
  m.parked=nil
  if identity.name~=p.name or identity.house~=p.house or clock.stamp<p.stamp then return nil,'identity or clock changed' end
  return p.store
end
function M.drop_park(m) m.parked=nil end
function M.poll_load(m,wall,ready)
  local l=m.load
  if not l then return nil end
  if wall<l.wall or wall-l.wall>180 then m.load=nil; return {status='timeout'} end
  if not l.confirmed or not l.player_confirmed or not ready then return nil end
  m.load=nil
  if l.file and read(l.file.path,MAX_SAVE)~=l.bytes then return {status='changed'} end
  return {status=l.status,profile=l.profile}
end
function M.expire(m,wall)
  if m.saving and (wall<m.saving.wall or wall-m.saving.wall>120) then m.saving=nil end
  if m.parked and (wall<m.parked.wall or wall-m.parked.wall>120) then m.parked=nil end
end
return M
