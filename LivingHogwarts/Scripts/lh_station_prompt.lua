local P={}
function P.new() return {blocked={}} end
function P.reset(p) p.owned=nil; p.blocked={}; p.next_scan=nil; p.retiring=nil end
local function same(a,b)
  return a and b and a.name==b.name and a.key==b.key and a.map==b.map and a.actor==b.actor and a.callout==b.callout
end
function P.release(p,read,write)
  local o=p.owned
  if not o then return true end
  local v=read(o)
  if not same(o,v) or v.permission~=3 then p.blocked[o.key]=true; p.owned=nil; return false end
  if v.vacant~=true then return false end
  local after=write(v,o.permission)
  p.owned=nil
  if after~=o.permission then p.blocked[o.key]=true; return false end
  return true
end
function P.tick(p,enabled,wall,select,read,write)
  if p.owned then
    local v=read(p.owned)
    if not same(p.owned,v) or v.permission~=3 then p.blocked[p.owned.key]=true; p.owned=nil; p.retiring=true; return end
    -- Do not remove the vanilla permission while a station is in use.
    if v.vacant==true and (p.retiring or not enabled or v.near~=true) then P.release(p,read,write); p.retiring=nil end
    return
  end
  if p.retiring or not enabled or (p.next_scan and wall<p.next_scan) then return end
  p.next_scan=wall+3
  local v=select()
  if not v or p.blocked[v.key] or v.vacant~=true or v.near~=true or v.option~=true or (v.permission~=0 and v.permission~=1) then return end
  if write(v,3)==3 then p.owned=v else p.blocked[v.key]=true end
end
return P
