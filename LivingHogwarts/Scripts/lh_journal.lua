-- Append-only verified events; never executes serialized data as Lua code.
local J={}
local fields={'id','kind','day','minute','subject','score','spell','npc','activity','house','amount','reason'}
local numeric={day=true,minute=true,score=true,amount=true}
function J.encode(e)
  local out={}
  for _,k in ipairs(fields) do
    local v=e[k]
    if v~=nil and not tostring(v):match('^[%w_:%-%.]+$') then return nil,'invalid field' end
    out[#out+1]=v==nil and '' or tostring(v)
  end
  return table.concat(out,'\t')
end
function J.decode(line)
  local out,i={},0
  for v in (line..'\t'):gmatch('(.-)\t') do
    i=i+1; local k=fields[i]; if not k then return nil end
    if v~='' then
      if not v:match('^[%w_:%-%.]+$') then return nil end
      if numeric[k] then out[k]=tonumber(v); if not out[k] then return nil end else out[k]=v end
    end
  end
  if i~=#fields then return nil end
  return out
end
function J.replay(path,s,apply)
  local f=io.open(path,'rb'); if not f then return 0 end
  local n=0
  for line in f:lines() do
    local e=J.decode(line)
    if not e then f:close(); return nil,'corrupt journal at '..(n+1) end
    local ok,err=apply(s,e)
    if not ok then f:close(); return nil,'invalid journal event '..(n+1)..': '..tostring(err) end
    n=n+1
  end
  f:close(); return n
end
function J.append(path,e)
  local line,err=J.encode(e); if not line then return nil,err end
  local f,why=io.open(path,'ab'); if not f then return nil,why end
  local ok,msg=f:write(line,'\n'); local closed,closeerr=f:close()
  if not ok or not closed then return nil,msg or closeerr end
  return true
end
return J
