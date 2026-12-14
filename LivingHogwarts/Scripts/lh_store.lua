-- Versioned, isolated journal. No game save editing or execution of saved text.
local Core=require('lh_core')
local J=require('lh_journal')
local S={}
local function copy(t)
  if type(t)~='table' then return t end
  local r={} for k,v in pairs(t) do r[k]=copy(v) end return r
end
local function stamp(e) return e.day*1440+(e.minute or 0) end
function S.new(house)
  return {state=Core.new(house),house=house,last=-1,locked=false,count=0,records={}}
end
function S.open(path,house,current,identity)
  if type(path)~='string' or not (path:match('^%a:[/\\]') or path:sub(1,1)=='/') then return nil,'absolute profile path required' end
  local s=S.new(house)
  if identity~=nil and (type(identity)~='string' or #identity>512 or #identity==0) then return nil,'invalid identity' end
  local hex=(identity or ''):gsub('.',function(c) return string.format('%02x',string.byte(c)) end)
  local header='LH3\t'..house..'\t'..hex
  local f=io.open(path,'rb')
  if not f then
    -- Never truncate an inaccessible existing file. Append mode preserves it.
    local a,err=io.open(path,'a+b'); if not a then return nil,err end
    local size=a:seek('end')
    if size~=0 then a:close(); return nil,'existing profile unreadable' end
    local ok=a:write(header,'\n'); local closed=a:close()
    if not ok or not closed then return nil,'profile creation failed' end
    f=io.open(path,'rb'); if not f then return nil,'profile unreadable' end
  end
  if f:read('*l')~=header then f:close(); return nil,'profile version or house mismatch' end
  for line in f:lines() do
    local e=J.decode(line)
    if not e or type(e.day)~='number' or type(e.minute)~='number' or e.minute<0 or e.minute>=1440 or stamp(e)<s.last then
      f:close(); return nil,'invalid profile record'
    end
    local ok,err=Core.apply(s.state,e)
    if not ok then f:close(); return nil,'invalid profile event: '..tostring(err) end
    s.last=stamp(e); s.count=s.count+1; s.records[#s.records+1]=line
    if s.count>20000 then f:close(); return nil,'profile limit reached; archive required' end
  end
  f:close()
  if current<s.last then return nil,'loaded game is older than profile; use a separate profile or restore matching backup' end
  s.path=path
  return s
end
function S.serialize(s,identity)
  if s.locked or type(identity)~='string' or #identity==0 or #identity>512 or #s.records~=s.count then return nil end
  local hex=identity:gsub('.',function(c) return string.format('%02x',string.byte(c)) end)
  return 'LH3\t'..s.house..'\t'..hex..'\n'..(#s.records>0 and (table.concat(s.records,'\n')..'\n') or '')
end
function S.restore(data,house,current,identity)
  if type(data)~='string' or type(identity)~='string' or #identity==0 or #identity>512 or #data>8*1024*1024 or data:sub(-1)~='\n' then return nil,'invalid checkpoint' end
  local hex=identity:gsub('.',function(c) return string.format('%02x',string.byte(c)) end)
  local header='LH3\t'..house..'\t'..hex
  local s=S.new(house); local first=true
  for line in data:gmatch('([^\n]*)\n') do
    if first then if line~=header then return nil,'checkpoint belongs to another character' end; first=false
    else
      local e=J.decode(line)
      if not e then return nil,'invalid checkpoint event' end
      if type(e.day)~='number' or type(e.minute)~='number' or e.minute~=math.floor(e.minute) or e.minute<0 or e.minute>=1440 or stamp(e)<s.last or s.count>=20000 then return nil,'invalid checkpoint timestamp or limit' end
      local ok,err=Core.apply(s.state,e); if not ok then return nil,err end
      s.last=stamp(e); s.count=s.count+1; s.records[#s.records+1]=line
    end
  end
  if first or s.last>current then return nil,'checkpoint is newer than loaded game' end
  return s
end
function S.commit(s,e)
  if s.locked then return false,'profile locked' end
  if type(e)~='table' or type(e.day)~='number' or type(e.minute)~='number' or e.minute~=math.floor(e.minute) or e.minute<0 or e.minute>=1440 then return false,'event timestamp required' end
  if type(e.id)=='string' and s.state.seen[e.id] then return false,'duplicate' end
  if stamp(e)<s.last then s.locked=true; return false,'time rewind' end
  if s.count>=20000 then s.locked=true; return false,'profile limit reached' end
  local candidate=copy(s.state)
  local ok,err=Core.apply(candidate,e); if not ok then return false,err end
  local line=J.encode(e)
  if not line then return false,'event cannot be serialized' end
  if s.path then
    local saved,why=J.append(s.path,e)
    if not saved then s.locked=true; return false,'profile write failed: '..tostring(why) end
  end
  s.state=candidate; s.last=stamp(e); s.count=s.count+1; s.records[#s.records+1]=line
  return true
end
return S
