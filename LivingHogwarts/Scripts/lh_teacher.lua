-- Actual teacher presence at a configured teaching station. A supervised
-- exercise is a mod-side distinction, not a claim of native teacher approval.
local T={}
local function validid(x) return type(x)=='string' and #x<=65 and x:match('^[%w_:%-%.]+$')~=nil end
function T.new() return {} end
function T.reset(t) t.previous=nil; t.seconds=0; t.minutes=0 end
local function good(v)
  return v and v.clock and type(v.clock.stamp)=='number' and type(v.wall)=='number' and validid(v.npc) and validid(v.subject) and type(v.actor)=='string' and type(v.teacher)=='string' and type(v.station)=='string' and type(v.map)=='string'
end
local function same(a,b)
  return a.actor==b.actor and a.teacher==b.teacher and a.station==b.station and a.map==b.map and a.npc==b.npc and a.subject==b.subject and a.clock.day==b.clock.day
end
function T.sample(t,v)
  if not good(v) then T.reset(t); return end
  local p=t.previous
  if not good(p) or not same(p,v) then T.reset(t); t.previous=v; return end
  local dt=v.clock.stamp-p.clock.stamp; local wall=v.wall-p.wall
  if dt<0 or dt>5 or wall<0 or wall>6 then T.reset(t); t.previous=v; return end
  t.previous=v; t.seconds=math.min(120,t.seconds+wall); t.minutes=math.min(60,t.minutes+dt)
end
function T.evidence(t,state,e,v)
  local p=t.previous
  if e.kind~='classwork' or not good(v) or not good(p) or not same(p,v) or t.seconds<15 or t.minutes<3 or v.clock.stamp<p.clock.stamp or v.clock.stamp-p.clock.stamp>5 or v.wall<p.wall or v.wall-p.wall>6 or e.day~=v.clock.day or e.minute~=v.clock.minute or e.subject~=v.subject then return nil end
  local k=e.day..':'..e.subject
  if state.supervised[k] then return nil end
  return {id='supervised:'..k,kind='supervised',day=e.day,minute=e.minute,subject=e.subject,npc=v.npc,reason=e.id}
end
function T.track(s,e)
  s.supervision_source=e.kind=='classwork' and {id=e.id,subject=e.subject,day=e.day,minute=e.minute} or nil
end
function T.apply(s,e,lesson)
  local p=s.supervision_source; local k=e.day..':'..e.subject
  if not validid(e.npc) or not lesson or lesson[3]~=e.subject or not p or p.id~=e.reason or p.subject~=e.subject or p.day~=e.day or p.minute~=e.minute or e.id~='supervised:'..k or s.supervised[k] then return false,'missing supervised classroom evidence' end
  s.supervised[k]={npc=e.npc,minute=e.minute}
  return true
end
return T
