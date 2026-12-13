-- Timed solo broom course over three existing loaded landmarks.
-- No spawned rings, teleports, scripted speed or simulated opponents.
local B={}
local function num(n) return type(n)=='number' and n==n and math.abs(n)<100000000 end
local function pos(p) return p and num(p.x) and num(p.y) and num(p.z) end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)/100 end
local function good(v)
  return v and v.clock and num(v.clock.stamp) and type(v.wall)=='number' and v.wall==v.wall and v.wall>=0 and v.wall<10000000000 and v.travel=='broom' and v.flight and v.flight.force_landing==false and type(v.flight.actor)=='string' and type(v.actor)=='string' and type(v.map)=='string' and pos(v.pos)
end
local function target(v,map)
  return v and type(v.id)=='string' and #v.id<=60 and v.id:match('^[%w_:%-%.]+$') and v.map==map and v.available==true and pos(v.pos)
end
function B.new() return {} end
function B.reset(b) b.run=nil end
function B.start(b,v,landmarks)
  if b.run or not good(v) then return false end
  local counts={}
  for _,l in ipairs(landmarks or {}) do if target(l,v.map) then counts[l.id]=(counts[l.id] or 0)+1 end end
  local points,used={},{}; local from=v.pos
  for i=1,3 do
    local best,bestd
    for _,l in ipairs(landmarks or {}) do
      if target(l,v.map) and counts[l.id]==1 and not used[l.id] then
        local d=dist(from,l.pos)
        if d>=100 and d<=700 and (not bestd or d<bestd or (d==bestd and l.id<best.id)) then best,bestd=l,d end
      end
    end
    if not best then return false end
    points[i]=best; used[best.id]=true; from=best.pos
  end
  b.run={points=points,index=1,previous=v,start=v.wall,metres=0,leg=0,actor=v.actor,map=v.map,broom=v.flight.actor}
  return true
end
function B.current(b) local r=b.run; return r and r.points[r.index] end
function B.arrival_candidate(b,v)
  local t=B.current(b)
  return t and good(v) and dist(v.pos,t.pos)<=25
end
function B.hint(b,v)
  local t=B.current(b)
  if not t or not good(v) then return nil end
  local dx,dy,dz=t.pos.x-v.pos.x,t.pos.y-v.pos.y,t.pos.z-v.pos.z
  local direction='ориентир'
  if num(v.yaw) and (dx~=0 or dy~=0) then
    local angle=(math.deg(math.atan(dy,dx))-v.yaw+180)%360-180
    direction=math.abs(angle)<20 and 'прямо' or angle>0 and ('правее '..math.floor(angle)..'°') or ('левее '..math.floor(-angle)..'°')
  end
  return string.format('Полёт %d/3: %s | %d м, %s, высота %+d м',b.run.index,t.id,math.floor(dist(v.pos,t.pos)),direction,math.floor(dz/100))
end
function B.sample(b,v,live,seq)
  local r=b.run
  if not r then return nil end
  local p=r.previous
  if not good(v) or v.actor~=r.actor or v.map~=r.map or v.flight.actor~=r.broom then B.reset(b); return nil,'Полёт прерван' end
  local dt=v.clock.stamp-p.clock.stamp; local wall=v.wall-p.wall; local d=dist(p.pos,v.pos)
  if dt<0 or dt>5 or wall<0 or wall>6 or d>math.max(15,wall*55) or (wall==0 and d>2) or v.wall-r.start>900 then B.reset(b); return nil,'Нарушена непрерывность полёта' end
  r.previous=v; r.metres=r.metres+d; r.leg=r.leg+d
  local t=r.points[r.index]
  if dist(v.pos,t.pos)>25 or r.leg<65 then return nil end
  if not target(live,r.map) or live.id~=t.id or dist(live.pos,t.pos)>2 then B.reset(b); return nil,'Ориентир больше не подтверждён' end
  if r.index<3 then r.index=r.index+1; r.leg=0; return nil,'Ориентир пройден: '..t.id end
  local seconds=v.wall-r.start
  B.reset(b)
  if seconds<10 or r.metres<200 or r.metres>50000 then return nil,'Результат не прошёл проверку' end
  return {id='broom_course:'..v.clock.day..':'..seq,kind='broom_course',day=v.clock.day,minute=v.clock.minute,reason='three_landmarks',amount=math.floor(r.metres),score=math.floor(seconds)},'Маршрут завершён'
end
return B
