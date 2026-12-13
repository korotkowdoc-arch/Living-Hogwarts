-- Practical utility magic: continuous player-owned Lumos use, independent
-- from combat hit counting. Optional local light radius lease.
local L={}
local function num(x) return type(x)=='number' and x==x and math.abs(x)<10000000000 end
local function good(v)
  return v and v.clock and num(v.clock.stamp) and num(v.wall) and type(v.actor)=='string' and type(v.tool)=='string' and type(v.ember)=='string' and type(v.map)=='string' and v.active==true
end
local function same(a,b)
  return good(a) and good(b) and a.actor==b.actor and a.tool==b.tool and a.ember==b.ember and a.map==b.map
end
function L.new() return {blocked={},manual=false} end
function L.toggle(l) l.manual=not l.manual; return l.manual end
function L.enabled(l,cfg) return cfg.experimental_lumos_radius==true and (cfg.developer_shortcuts~=true or cfg.lumos_manual_mode~=true or l.manual==true) end
function L.reset(l) l.previous=nil; l.seconds=0; l.minutes=0; l.emitted=false end
function L.reset_mode(l) l.manual=false end
function L.sample(l,s,v)
  local p=l.previous
  if not good(v) or not same(p,v) or p.clock.day~=v.clock.day then L.reset(l); l.previous=good(v) and v or nil; return nil end
  local dt=v.clock.stamp-p.clock.stamp; local wall=v.wall-p.wall
  if dt<0 or dt>5 or wall<0 or wall>6 then L.reset(l); l.previous=v; return nil end
  l.previous=v; l.seconds=l.seconds+wall; l.minutes=l.minutes+dt
  if l.emitted or l.seconds<30 or l.minutes<5 or (s.lumos_days or {})[v.clock.day] then return nil end
  l.emitted=true
  return {id='lumos_use:'..v.clock.day,kind='lumos_use',day=v.clock.day,minute=v.clock.minute,spell='lumos',subject='charms',amount=30,reason='continuous_light'}
end
function L.rank(s)
  local n=s.lumos_total or 0
  return n>=15 and 3 or n>=7 and 2 or n>=3 and 1 or 0
end
local function light(v)
  return v and type(v.actor)=='string' and type(v.tool)=='string' and type(v.ember)=='string' and type(v.map)=='string' and type(v.component)=='string' and num(v.radius) and v.radius>=50 and v.radius<=10000
end
local function match(a,b) return light(a) and light(b) and a.actor==b.actor and a.tool==b.tool and a.ember==b.ember and a.map==b.map and a.component==b.component end
local function close(a,b) return num(a) and num(b) and math.abs(a-b)<0.05 end
local function block(l,v)
  l.blocked[v.ember]=true
  local n=0; for _ in pairs(l.blocked) do n=n+1 end
  if n>=256 then l.disabled=true end
end
function L.release(l,v,write)
  local o=l.owned; l.owned=nil
  if not o then return nil end
  if match(o.view,v) and close(v.radius,o.applied) then
    local after=write(v,o.base)
    if close(after,o.base) then return after end
  end
  block(l,o.view)
end
function L.effect(l,s,v,enabled,write)
  if l.owned then
    if not match(l.owned.view,v) then block(l,l.owned.view); l.owned=nil
    elseif not close(v.radius,l.owned.applied) then block(l,v); l.owned=nil
    elseif not enabled or v.active~=true then L.release(l,v,write); return
    else return end
  end
  if not enabled or l.disabled or not good(v) or not light(v) or l.blocked[v.ember] or L.rank(s)==0 then return end
  local radius=v.radius*(1+0.1*L.rank(s))
  if radius>10000 then return end
  local after=write(v,radius)
  if close(after,radius) then l.owned={view=v,base=v.radius,applied=radius}
  else block(l,v) end
end
function L.apply(s,e)
  if e.id~='lumos_use:'..e.day or e.spell~='lumos' or e.subject~='charms' or e.amount~=30 or e.reason~='continuous_light' or type(e.minute)~='number' or e.minute~=math.floor(e.minute) or e.minute<0 or e.minute>=1440 or s.lumos_days[e.day] then return false,'invalid continuous light evidence' end
  s.lumos_days[e.day]=true; s.lumos_total=s.lumos_total+1
  return true
end
return L
