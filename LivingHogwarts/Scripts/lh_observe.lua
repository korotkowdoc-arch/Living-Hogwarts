-- Converts sampled real positions and game-clock intervals into conservative events.
local Core=require('lh_core')
local Zones=require('lh_zones')
local O={}
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<100000000 end
function O.position(p) return p and finite(p.x) and finite(p.y) and finite(p.z) end
local function dist2(a,b) return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2 end
local function zone(p,map,z)
  return z.map==map and O.position(z) and finite(z.radius) and z.radius>0 and finite(z.height) and z.height>0
    and (p.x-z.x)^2+(p.y-z.y)^2<=z.radius^2 and math.abs(p.z-z.z)<=z.height
end
local function cell(p,map)
  -- A compact deterministic map key; not a claim about a named POI.
  local h=0
  for i=1,#map do h=(h*131+map:byte(i))%2147483647 end
  return string.format('%d:%d:%d:%d',h,math.floor(p.x/5000),math.floor(p.y/5000),math.floor(p.z/2500))
end
function O.new() return {previous=nil,lesson=nil,presence=0,near={},lastcell=nil,celltime=0} end
function O.reset(o) o.previous=nil; o.lesson=nil; o.presence=0; o.near={}; o.lastcell=nil; o.celltime=0 end
function O.sample(o,s,cfg,state)
  local out={}
  if not s or not s.clock or not O.position(s.pos) or type(s.map)~='string' or s.map=='' or type(s.actor)~='string' or type(s.wall)~='number' or s.wall~=s.wall or math.abs(s.wall)>10000000000 then O.reset(o); return out end
  local prev=o.previous
  o.previous=s
  local dt=prev and s.clock.stamp-prev.clock.stamp or 0
  local wall=prev and s.wall-prev.wall or 0
  if not prev or prev.actor~=s.actor or prev.map~=s.map or dt<0 or dt>5 or wall<0 or wall>6 or dist2(s.pos,prev.pos)>2000^2 then
    O.reset(o); o.previous=s; return out
  end
  local c=s.clock
  local function event(kind,key,extra)
    local e={id=kind..':'..key,kind=kind,day=c.day,minute=c.minute}
    for k,v in pairs(extra or {}) do e[k]=v end
    out[#out+1]=e
  end
  if s.travel=='broom' or prev.travel=='broom' then
    O.reset(o); o.previous=s; return out
  end
  if cfg.exploration then
    local k=cell(s.pos,s.map)
    if o.lastcell~=k then o.lastcell=k; o.celltime=0
    elseif dist2(s.pos,prev.pos)>10^2 then o.celltime=o.celltime+dt end
    if o.celltime>=2 then event('explore',k,{reason=k}); o.celltime=0 end
  end
  local l=Core.active(c,state)
  local z=l and cfg.school and cfg.school.zones and cfg.school.zones[l[3]]
  local key=l and c.day..':'..l[3]
  local here=l and ((z and zone(s.pos,s.map,z) and zone(prev.pos,prev.map,z)) or Zones.present(s,prev,l[3],cfg.school))
  if here and s.combat~=true and prev.combat~=true and s.asleep~=true and prev.asleep~=true and Core.active(prev.clock,state)==l and prev.clock.day==c.day then
    if o.lesson~=key then o.lesson=key; o.presence=0 end
    o.presence=o.presence+dt
    local threshold=math.max(10,math.min(60,cfg.school.min_minutes or 10))
    if o.presence>=threshold then event('presence',key,{subject=l[3],amount=math.min(60,o.presence)}); o.presence=0 end
  else o.lesson=nil; o.presence=0 end
  local near={}
  for id,p in pairs(s.npcs or {}) do
    local old=prev.npcs and prev.npcs[id]
    if O.position(p) and O.position(old) and dist2(s.pos,p)<=350^2 and dist2(prev.pos,old)<=350^2 and prev.clock.day==c.day then
      near[id]=(o.near[id] or 0)+dt
      if near[id]>=3 then event('encounter',c.day..':'..id,{npc=id,amount=math.min(60,near[id])}); near[id]=0 end
    end
  end
  o.near=near
  return out
end
return O
