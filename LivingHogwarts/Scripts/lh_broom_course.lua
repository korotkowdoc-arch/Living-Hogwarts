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
function B.reset(b) b.run=nil; b.ticket=nil end
function B.start(b,v,landmarks)
  if b.run or not good(v) then return false end
  local counts={}
  for _,l in ipairs(landmarks or {}) do if target(l,v.map) then counts[l.id]=(counts[l.id] or 0)+1 end end
  local used={}; local budget=1500
  local function search(from,depth)
    if depth==4 then return {} end
    local choices={}
    for _,l in ipairs(landmarks or {}) do
      if target(l,v.map) and counts[l.id]==1 and not used[l.id] then
        local d=dist(from,l.pos)
        if d>=100 and d<=700 then choices[#choices+1]={v=l,d=d} end
      end
    end
    table.sort(choices,function(a,b) if a.d~=b.d then return a.d<b.d end return a.v.id<b.v.id end)
    for i=1,math.min(24,#choices) do
      if budget<=0 then return nil end
      budget=budget-1; local l=choices[i].v; used[l.id]=true
      local tail=search(l.pos,depth+1); used[l.id]=nil
      if tail then table.insert(tail,1,l); return tail end
    end
  end
  local points=search(v.pos,1)
  if not points then return false end
  b.run={points=points,index=1,previous=v,start=v.wall,metres=0,leg=0,actor=v.actor,map=v.map,broom=v.flight.actor}
  return true
end
-- Stable four-anchor race: start at a real landmark and use the same
-- ordered route whenever the same set of loaded anchors is available.
local function map_key(map)
  local h=0; for i=1,#map do h=(h*131+map:byte(i))%2147483647 end
  return 'map'..h
end
function B.key(map,start,a,b,c)
  return table.concat({map,start,a,b,c},'|')
end
function B.start_race(b,v,landmarks,records)
  if b.run or not good(v) then return false end
  local counts,byid={},{}
  for _,l in ipairs(landmarks or {}) do if target(l,v.map) then counts[l.id]=(counts[l.id] or 0)+1; byid[l.id]=l end end
  local anchor,near
  for id,l in pairs(byid) do
    local d=dist(v.pos,l.pos)
    if counts[id]==1 and d<=25 and (not near or d<near or (d==near and id<anchor.id)) then anchor,near=l,d end
  end
  if not anchor then return false end
  local mk=map_key(v.map)
  local function leg(a,z) local d=dist(a.pos,z.pos); return d>=100 and d<=700 end
  local points,record
  -- Prefer a previously completed route from this starting anchor.
  for k,r in pairs(records or {}) do
    if r.map==mk and r.start==anchor.id then
      local a,c,d=byid[r.a],byid[r.b],byid[r.c]
      if a and c and d and anchor.id~=a.id and anchor.id~=c.id and anchor.id~=d.id and a.id~=c.id and a.id~=d.id and c.id~=d.id and counts[a.id]==1 and counts[c.id]==1 and counts[d.id]==1 and leg(anchor,a) and leg(a,c) and leg(c,d) and (not record or k<record.key) then points={a,c,d}; record={key=k,best=r.best} end
    end
  end
  if not points then
    local used={[anchor.id]=true}; local budget=1500
    local function search(from,depth)
      if depth==4 then return {} end
      local choices={}
      for id,l in pairs(byid) do if counts[id]==1 and not used[id] and leg(from,l) then choices[#choices+1]={v=l,d=dist(from.pos,l.pos)} end end
      table.sort(choices,function(a,b) if a.d~=b.d then return a.d<b.d end return a.v.id<b.v.id end)
      for i=1,math.min(24,#choices) do
        if budget<=0 then return nil end
        budget=budget-1; local l=choices[i].v; used[l.id]=true
        local tail=search(l,depth+1); used[l.id]=nil
        if tail then table.insert(tail,1,l); return tail end
      end
    end
    points=search(anchor,1)
  end
  if not points then return false end
  b.run={points=points,index=1,previous=v,start=v.wall,metres=0,leg=0,actor=v.actor,map=v.map,broom=v.flight.actor,race={map=mk,anchor=anchor.id,best=record and record.best}}
  return true
end
-- A fixed course is authored against actual available landmarks, not generated from the nearest points.
function B.arm(b,v,entry,landmarks)
  if b.run or b.ticket or not v or v.travel~='foot' or v.onfoot~=true or v.combat~=false or v.asleep~=false or not v.clock or not num(v.clock.stamp) or type(v.wall)~='number' or v.wall~=v.wall or v.wall<0 or v.wall>=10000000000 or type(v.actor)~='string' or type(v.map)~='string' or not pos(v.pos) or type(entry)~='table' or type(entry.anchors)~='table' or #entry.anchors~=4 then return false end
  local rows,counts={},{}
  for _,l in ipairs(landmarks or {}) do if target(l,v.map) then rows[l.id]=l; counts[l.id]=(counts[l.id] or 0)+1 end end
  local points,used={},{}
  for _,id in ipairs(entry.anchors) do
    if counts[id]~=1 or used[id] then return false end
    local l=rows[id]
    if #points==0 then if dist(v.pos,l.pos)>25 then return false end
    else local d=dist(points[#points].pos,l.pos); if d<100 or d>700 then return false end end
    used[id]=true; points[#points+1]=l
  end
  b.ticket={points=points,actor=v.actor,map=v.map,day=v.clock.day,wall=v.wall,stamp=v.clock.stamp}
  return true
end
function B.poll_ticket(b,v,live,records,wall)
  local t=b.ticket; if not t then return nil end
  if not v or v.actor~=t.actor or v.map~=t.map or not v.clock or v.clock.day~=t.day or v.clock.stamp<t.stamp or v.clock.stamp-t.stamp>30 or wall<t.wall or wall-t.wall>120 or not pos(v.pos) or dist(v.pos,t.points[1].pos)>25 then b.ticket=nil; return 'expired' end
  if v.travel=='foot' then
    if v.onfoot==true and v.combat==false and v.asleep==false then return nil end
    b.ticket=nil; return 'expired'
  end
  if v.travel=='mount' and not v.mount then return nil end
  if not good(v) then b.ticket=nil; return 'expired' end
  local points={}
  for i,l in ipairs(t.points) do
    local current=live(v.map,l.id)
    if not target(current,v.map) or current.id~=l.id or dist(current.pos,l.pos)>2 then b.ticket=nil; return 'expired' end
    if i>1 then points[#points+1]=current end
  end
  local mk=map_key(v.map); local anchor=t.points[1].id
  local old=records and records[B.key(mk,anchor,points[1].id,points[2].id,points[3].id)]
  b.ticket=nil
  b.run={points=points,index=1,previous=v,start=v.wall,metres=0,leg=0,actor=v.actor,map=v.map,broom=v.flight.actor,race={map=mk,anchor=anchor,best=old and old.best}}
  return 'started'
end
-- Segment/sphere intersection catches fast fly-throughs between samples.
local function crosses(a,b,p)
  local x,y,z=b.x-a.x,b.y-a.y,b.z-a.z
  local len=x*x+y*y+z*z
  local t=len>0 and math.max(0,math.min(1,((p.x-a.x)*x+(p.y-a.y)*y+(p.z-a.z)*z)/len)) or 0
  return dist({x=a.x+t*x,y=a.y+t*y,z=a.z+t*z},p)<=25
end
function B.current(b) local r=b.run; return r and r.points[r.index] end
function B.arrival_candidate(b,v)
  local t=B.current(b)
  return t and good(v) and b.run.previous and crosses(b.run.previous.pos,v.pos,t.pos)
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
  local extra=b.run.race and (' | '..math.floor(v.wall-b.run.start)..' сек.'..(b.run.race.best and (' / рекорд '..b.run.race.best..' сек.') or '')) or ''
  local splits=b.run.splits
  if splits and #splits>0 then extra=extra..' | отсечки '..table.concat(splits,' / ')..' сек.' end
  return string.format('Полёт %d/3: %s | %d м, %s, высота %+d м',b.run.index,t.id,math.floor(dist(v.pos,t.pos)),direction,math.floor(dz/100))..extra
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
  if not crosses(p.pos,v.pos,t.pos) or r.leg<65 then return nil end
  if not target(live,r.map) or live.id~=t.id or dist(live.pos,t.pos)>2 then B.reset(b); return nil,'Ориентир больше не подтверждён' end
  if r.index<3 then
    r.splits=r.splits or {}; r.splits[r.index]=math.floor(v.wall-r.start)
    r.index=r.index+1; r.leg=0
    return nil,'Ориентир пройден: '..t.id..' | '..r.splits[r.index-1]..' сек.'
  end
  local seconds=v.wall-r.start
  B.reset(b)
  if seconds<10 or r.metres<200 or r.metres>50000 then return nil,'Результат не прошёл проверку' end
  local e={id='broom_course:'..v.clock.day..':'..seq,kind='broom_course',day=v.clock.day,minute=v.clock.minute,reason='three_landmarks',amount=math.floor(r.metres),score=math.floor(seconds)}
  if r.race then
    e.kind='broom_race'; e.id='broom_race:'..v.clock.day..':'..seq; e.reason=r.race.map; e.activity=r.race.anchor; e.subject=r.points[1].id; e.spell=r.points[2].id; e.npc=r.points[3].id
  end
  return e,'Маршрут завершён'
end
return B
