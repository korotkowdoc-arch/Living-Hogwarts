-- Pair setup and native solved callback, with actor and player continuity.
local A={}
function A.new() return {} end
function A.reset(a) a.active=nil end
function A.setup(a,v,c,poi)
  a.active=nil
  if not v or not c or not poi then return end
  a.active={actor=v.actor,player=v.player,map=v.map,poi=poi,stamp=c.stamp}
end
function A.finish(a,v,c,solved)
  local p=a.active
  if not p or not v or not c or v.actor~=p.actor or v.player~=p.player or v.map~=p.map or c.stamp<p.stamp or c.stamp-p.stamp>120 then A.reset(a); return nil end
  if solved~=true then return nil end
  A.reset(a)
  return {id='astronomy:'..p.poi,kind='astronomy',subject='astronomy',day=c.day,minute=c.minute,reason=p.poi}
end
return A
