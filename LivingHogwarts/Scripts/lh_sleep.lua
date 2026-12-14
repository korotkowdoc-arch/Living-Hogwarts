-- Continuous sleep in the player's actual bed, including midnight.
-- Native waiting/time jumps and generic station occupation are not sleep.
local S={}
function S.new() return {} end
function S.reset(s) s.previous=nil; s.minutes=0; s.seconds=0; s.emitted=false; s.wake_attempted=false end
local function good(v)
  return v and v.clock and type(v.clock.stamp)=='number' and v.clock.stamp==v.clock.stamp and type(v.wall)=='number' and v.wall==v.wall and v.own==true and v.asleep==true and v.combat==false and type(v.actor)=='string' and type(v.key)=='string' and type(v.map)=='string'
end
local function same(a,b) return a.actor==b.actor and a.map==b.map and a.key==b.key end
function S.sample(s,v)
  if not good(v) then S.reset(s); return end
  local p=s.previous
  if not good(p) or not same(p,v) then S.reset(s); s.previous=v; return end
  local dt=v.clock.stamp-p.clock.stamp; local wall=v.wall-p.wall
  if dt<0 or dt>5 or wall<0 or wall>6 then S.reset(s); s.previous=v; return end
  s.previous=v
  s.minutes=(s.minutes or 0)+dt; s.seconds=(s.seconds or 0)+wall
  if not s.emitted and s.minutes>=60 and s.seconds>=30 then
    s.emitted=true
    return {id='bed_sleep:'..v.clock.day,kind='bed_sleep',day=v.clock.day,minute=v.clock.minute,amount=60,reason='own_bed'}
  end
end
function S.wake(s,v,owned,enabled)
  if enabled~=true or s.wake_attempted or not s.emitted or not good(v) or not s.previous or not same(s.previous,v) or s.previous.clock.stamp~=v.clock.stamp or not owned or owned.kind~='bed' or not same(owned,v) or v.clock.minute<420 or v.clock.minute>=480 then return false end
  s.wake_attempted=true
  return true
end
return S
