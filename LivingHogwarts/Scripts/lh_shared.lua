-- Shared practical work: a continuous observed companion is required at every result.
local S={}
function S.new() return {previous=nil,near=nil,practice={}} end
function S.reset(s) s.previous=nil; s.near=nil; s.practice={} end
local function distance(a,b)
  if not a or not b then return math.huge end
  return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end
local function eligible(s)
  return s and s.clock and s.companion and s.combat==false and s.asleep==false and s.onfoot==true and distance(s.pos,s.companion.pos)<=500^2
end
function S.sample(s,v)
  local p=s.previous; s.previous=v
  if not eligible(p) or not eligible(v) or p.actor~=v.actor or p.map~=v.map or p.companion.id~=v.companion.id or p.clock.day~=v.clock.day or v.clock.stamp-p.clock.stamp<0 or v.clock.stamp-p.clock.stamp>5 or v.wall-p.wall<0 or v.wall-p.wall>6 or distance(p.pos,v.pos)>1500^2 or distance(p.companion.pos,v.companion.pos)>1500^2 then
    s.near=nil; s.practice={}; return
  end
  if not s.near then s.near={id=v.companion.id,seconds=0} end
  s.near.seconds=s.near.seconds+v.wall-p.wall
end
function S.result(s,c,subject,token,wall)
  local p=s.previous
  if not p or not s.near or s.near.seconds<10 or c.day~=p.clock.day or c.stamp-p.clock.stamp<0 or c.stamp-p.clock.stamp>2 or wall-p.wall<0 or wall-p.wall>4 then return nil end
  local r=s.practice[subject] or {}
  r[token]=true; s.practice[subject]=r
  local n=0 for _ in pairs(r) do n=n+1 end
  if n<2 then return nil end
  return {id='shared:'..c.day..':'..s.near.id,kind='social',activity='study',day=c.day,minute=c.minute,npc=s.near.id}
end
return S
