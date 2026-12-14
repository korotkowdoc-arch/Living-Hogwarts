-- Utility proficiency from native effects, never from key presses.
local U={}
local function num(n,limit) return type(n)=='number' and n==n and math.abs(n)<(limit or 10000000000) end
local function int(n,a,b) return num(n) and n==math.floor(n) and n>=a and n<=b end
local function same(a,b) return a and b and a.actor==b.actor and a.map==b.map and a.tool==b.tool end
local function eq(a,b) return num(a) and num(b) and math.abs(a-b)<0.0001 end
local function view(v)
  return v and type(v.actor)=='string' and type(v.map)=='string' and type(v.tool)=='string' and v.clock and num(v.clock.stamp) and num(v.wall) and num(v.outer,10000000) and v.outer>=0
end
function U.new() return {blocked={}} end
function U.reset(u) u.pulse=nil; u.stealth=nil end
function U.rank(s,spell)
  local days,total=0,0
  for _,n in pairs((s.utility or {})[spell] or {}) do days=days+1; total=total+n end
  if spell=='revelio' then
    return days>=10 and total>=30 and 3 or days>=5 and total>=15 and 2 or days>=2 and total>=6 and 1 or 0,days,total
  end
  return days>=15 and 3 or days>=7 and 2 or days>=3 and 1 or 0,days,total
end
function U.release(u,v,write)
  local o=u.owned
  if not o then return true end
  if not v then return false end
  if not same(o.view,v) or not eq(v.scale,o.applied) then u.blocked[o.view.tool]=true; u.owned=nil; return false end
  local after=write(v,o.base)
  if eq(after,o.base) then u.owned=nil; return true end
  u.blocked[o.view.tool]=true
  if num(after) and not eq(after,o.applied) then u.owned=nil end
  return false
end
function U.begin(u,s,v,enhance,write)
  if not view(v) or v.safe~=true or v.started~=false or v.stopped~=true or v.outer>10 or u.pulse or u.owned then return false end
  u.pulse={view=v,confirmed=false}
  local rank=U.rank(s,'revelio')
  if enhance~=true or rank==0 or u.blocked[v.tool] or not eq(v.scale,1) then return true end
  local desired=1+0.1*rank
  local after=write(v,desired)
  if eq(after,desired) then u.owned={view=v,base=v.scale,applied=after}
  elseif num(after) and not eq(after,v.scale) then
    u.owned={view=v,base=v.scale,applied=after}
    u.blocked[v.tool]=true
    local actual={actor=v.actor,map=v.map,tool=v.tool,scale=after}
    U.release(u,actual,write)
  else u.blocked[v.tool]=true end
  return true
end
function U.pulse(u,s,v,ending)
  local p=u.pulse
  if not p then return nil end
  local a=p.view
  if not view(v) or not same(a,v) or v.clock.day~=a.clock.day or v.clock.stamp<a.clock.stamp or v.clock.stamp-a.clock.stamp>5 or v.wall<a.wall or v.wall-a.wall>15 or v.safe~=true then u.pulse=nil; return nil end
  if v.started==true and v.stopped==false then p.confirmed=true end
  local n=((s.utility or {}).revelio or {})[v.clock.day] or 0
  if p.confirmed and v.outer>=100 and v.outer-a.outer>=100 and n<3 and not p.emitted then
    p.emitted=true
    if ending then u.pulse=nil end
    return {id='utility:revelio:'..v.clock.day..':'..(n+1),kind='utility_use',spell='revelio',subject='charms',reason='native_pulse',day=v.clock.day,minute=v.clock.minute,amount=math.min(10000,math.floor(v.outer/100))}
  end
  if ending or v.stopped==true and v.wall-a.wall>=2 then u.pulse=nil end
end
local function stealth(v)
  return v and type(v.actor)=='string' and type(v.map)=='string' and v.clock and num(v.clock.stamp) and num(v.wall) and v.safe==true and v.disillusioned==true and v.cloak==false and v.pos and num(v.pos.x,100000000) and num(v.pos.y,100000000) and num(v.pos.z,100000000)
end
function U.sneak(u,s,v)
  if not stealth(v) then u.stealth=nil; return nil end
  local p=u.stealth
  if not p or not same(p.previous,v) or p.previous.clock.day~=v.clock.day then u.stealth={previous=v,seconds=0,metres=0}; return nil end
  local a=p.previous; p.previous=v
  local dt=v.wall-a.wall; local minutes=v.clock.stamp-a.clock.stamp
  local d=math.sqrt((v.pos.x-a.pos.x)^2+(v.pos.y-a.pos.y)^2+(v.pos.z-a.pos.z)^2)/100
  if dt<0 or dt>6 or minutes<0 or minutes>5 or d>math.max(2,dt*6) or dt==0 and d>0.5 then u.stealth=nil; return nil end
  if dt>0 and d>=0.1 then p.seconds=p.seconds+dt; p.metres=p.metres+d end
  if p.seconds<20 or p.metres<30 or ((s.utility or {}).disillusionment or {})[v.clock.day] then return nil end
  return {id='utility:disillusionment:'..v.clock.day..':1',kind='utility_use',spell='disillusionment',subject='charms',reason='native_sneak',day=v.clock.day,minute=v.clock.minute,amount=math.min(10000,math.floor(p.metres))}
end
function U.apply(s,e)
  if e.subject~='charms' or not int(e.minute,0,1439) or not int(e.amount,1,10000) then return false,'invalid utility evidence' end
  local cap,reason,min
  if e.spell=='revelio' then cap,reason,min=3,'native_pulse',1
  elseif e.spell=='disillusionment' then cap,reason,min=1,'native_sneak',30
  else return false,'unknown utility spell' end
  if e.reason~=reason or e.amount<min then return false,'invalid utility proof' end
  local t=s.utility[e.spell]; local n=t[e.day] or 0
  if n>=cap or e.id~='utility:'..e.spell..':'..e.day..':'..(n+1) then return false,'utility cap or sequence' end
  t[e.day]=n+1
  return true
end
return U
