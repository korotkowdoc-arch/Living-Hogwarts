-- Small local, versioned, fail-closed data channel for the optional Windows bridge.
local T={}
local function integer(v,a,b) return type(v)=='number' and v==math.floor(v) and v>=a and v<=b end
function T.new(path)
  if path==nil then
    local temp=os.getenv('TEMP') or os.getenv('TMP')
    if temp then path=temp..'\\LivingHogwarts.flight.tsv' end
  end
  if type(path)~='string' or not path:match('^%a:[/\\]') then return nil end
  local address=tostring({}):match('0x(%x+)') or 'local'
  return {path=path,seq=0,session=tostring(os.time())..'-'..address}
end
function T.encode(t,sample,now)
  t.seq=t.seq+1
  local active=sample and integer(sample.speed_cm,0,10000) and integer(sample.boost_permille,0,1000) and type(sample.boost)=='boolean' and type(sample.hover)=='boolean'
  local speed=active and sample.speed_cm or 0
  local ratio=active and sample.boost_permille or 0
  local boost=active and sample.boost and 1 or 0
  local hover=active and sample.hover and 1 or 0
  return string.format('LHFL1\t%d\t%s\t%d\t%d\t%d\t%d\t%d\t%d\n',now,t.session,t.seq,active and 1 or 0,speed,ratio,boost,hover)
end
function T.write(t,sample)
  if not t then return false end
  local line=T.encode(t,sample,os.time())
  local f=io.open(t.path,'wb')
  if not f then return false end
  local ok=f:write(line); local closed=f:close()
  return ok~=nil and closed~=nil
end
return T
