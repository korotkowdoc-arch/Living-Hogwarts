-- Player-requested field trips to real, available landmarks. No fabricated coordinates.
local F={}
local Mount=require('lh_mount')
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<100000000 end
local function pos(p) return p and finite(p.x) and finite(p.y) and finite(p.z) end
local function dist(a,b)
  if not pos(a) or not pos(b) then return math.huge end
  return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function id(v) return type(v)=='string' and #v>0 and #v<=60 and v:match('^[%w_:%-%.]+$')~=nil end
function F.map_id(map)
  if type(map)~='string' or #map==0 then return nil end
  local h=0
  for i=1,#map do h=(h*131+map:byte(i))%2147483647 end
  return tostring(h)
end
function F.new() return {previous=nil,metres=0,seconds=0,arrival=0,token=nil} end
function F.reset(f) f.previous=nil; f.metres=0; f.seconds=0; f.arrival=0; f.token=nil end
local function safe_foot(s)
  return s and s.clock and s.travel=='foot' and s.onfoot==true and s.combat==false and s.asleep==false and pos(s.pos)
end
local function safe_broom(s)
  return s and s.clock and s.travel=='broom' and s.flight and type(s.flight.actor)=='string' and s.flight.force_landing==false and s.air_safe==true and pos(s.pos)
end
local function safe_mount(s) return s and s.clock and s.mount_safe==true and Mount.mode(s)~=nil and pos(s.pos) end
local function eligible(s,air,solo,mount)
  return safe_foot(s) or (solo~=false and ((air==true and safe_broom(s)) or (mount==true and safe_mount(s))))
end
function F.active(state,c)
  local t=state.field_trip
  if t and t.day==c.day and t.status=='active' then return t end
end
function F.offer(state,c,s,landmarks,seq,expedition,air,mount)
  if not eligible(s,air,true,mount) then return nil,'Поручение доступно только при безопасном управляемом перемещении' end
  if F.active(state,c) then return nil,'Уже есть активное поручение' end
  local chain=expedition==true and not state.academy.completed
  if chain and (state.field_counts[c.day] or 0)>=3 then return nil,'Три участка сегодняшней экспедиции уже пройдены' end
  if state.field_daily[c.day] and not state.academy.completed and not chain then return nil,'Полевое поручение сегодня уже выполнено' end
  local map=F.map_id(s.map)
  local best,bestd,bestscore
  local counts={}
  for _,l in ipairs(landmarks or {}) do if id(l.id) and l.map==s.map then counts[l.id]=(counts[l.id] or 0)+1 end end
  for _,l in ipairs(landmarks or {}) do
    local d=dist(s.pos,l.pos)
    if id(l.id) and counts[l.id]==1 and l.map==s.map and l.available==true and d>=4000 and d<=100000 and not state.field_visits[c.day..':'..map..':'..l.id] then
      local known=state.landmarks[map..':'..l.id]~=nil
      local score=d+(known and 1000000 or 0)
      if not best or score<bestscore or (score==bestscore and l.id<best.id) then best=l; bestd=d; bestscore=score end
    end
  end
  if not best then return nil,'Нет доступного ориентира поблизости; переместись в другую область' end
  local npc=s.travel=='foot' and s.companion and s.companion.id
  if not id(npc) or dist(s.pos,s.companion and s.companion.pos)>700 then npc=nil end
  return {id='field_offer:'..c.day..':'..seq,kind=chain and 'field_offer_chain' or 'field_offer',day=c.day,minute=c.minute,reason=best.id,spell=map,activity=npc and 'companion' or 'solo',npc=npc,amount=math.floor(bestd/100)},nil,best
end
-- An accepted school expedition may advance automatically only after the
-- preceding leg has actually been committed, with the same companion context.
function F.next_leg(state,c,s,landmarks,seq,previous,air,mount)
  local t=state.field_trip
  if not previous or not t or t.started~=previous.started or t.day~=c.day or t.status~='done' or not t.chain or state.academy.completed or (state.field_counts[c.day] or 0)>=3 then return nil end
  local e,msg,target=F.offer(state,c,s,landmarks,seq,true,air,mount)
  if not e then return nil,msg end
  if e.activity~=t.activity or e.npc~=t.npc then return nil,'Состав участников изменился; следующий участок можно выбрать вручную' end
  return e,nil,target
end
function F.cancel(t,c,seq)
  if not t or t.day~=c.day or t.status~='active' then return nil end
  return {id='field_cancel:'..c.day..':'..seq,kind='field_cancel',day=c.day,minute=c.minute,reason=t.target,spell=t.map,activity=t.activity,npc=t.npc}
end
function F.arrival_candidate(t,s,target)
  return t and s and target and target.available==true and target.id==t.target and target.map==s.map and F.map_id(s.map)==t.map and dist(s.pos,target.pos)<=1200
end
function F.hint(t,s,target)
  if not t or not s or not target or target.available~=true or target.id~=t.target or target.map~=s.map or F.map_id(s.map)~=t.map or not pos(s.pos) or not pos(target.pos) then return nil end
  local dx,dy,dz=target.pos.x-s.pos.x,target.pos.y-s.pos.y,target.pos.z-s.pos.z
  local direction='ориентир'
  if finite(s.yaw) and (dx~=0 or dy~=0) then
    local angle=(math.deg(math.atan(dy,dx))-s.yaw+180)%360-180
    direction=math.abs(angle)<20 and 'прямо' or angle>0 and ('правее '..math.floor(angle)..'°') or ('левее '..math.floor(-angle)..'°')
  end
  local metres=math.floor(dist(s.pos,target.pos)/100)
  local extra=(s.travel=='broom' or Mount.mode(s)=='mount_air') and (' | высота '..string.format('%+d',math.floor(dz/100))..' м'..(metres<=25 and ' | приземлись рядом' or '')) or ''
  return 'Экспедиция: '..target.id..' | '..metres..' м, '..direction..extra
end
function F.sample(f,t,s,target,live,air,mount)
  if not t or not eligible(s,air,t.activity=='solo',mount) or s.clock.day~=t.day or F.map_id(s.map)~=t.map then F.reset(f); return nil end
  local token=t.day..':'..t.map..':'..t.target..':'..(t.npc or '')..':'..t.started
  if f.token~=token then F.reset(f); f.token=token end
  local function companion(v)
    return t.activity~='companion' or (v.companion and v.companion.id==t.npc and dist(v.pos,v.companion.pos)<=1000)
  end
  local p=f.previous; f.previous=s
  if not p or not companion(p) or not companion(s) or p.actor~=s.actor or p.map~=s.map then
    f.metres=0; f.seconds=0; f.arrival=0; return nil
  end
  local dt=s.clock.stamp-p.clock.stamp; local wall=s.wall-p.wall; local step=dist(p.pos,s.pos)
  local transition=p.travel~=s.travel
  local m=Mount.mode(s)
  local limit=transition and 3000 or (s.travel=='broom' or m=='mount_air') and math.max(1500,wall*5500) or m=='mount_ground' and math.max(1000,wall*3000) or 2000
  if dt<0 or dt>5 or wall<0 or wall>6 or (wall==0 and step>200) or step>limit or (transition and (t.activity~='solo' or (p.travel~='foot' and s.travel~='foot') or not ((air==true and (p.travel=='broom' or s.travel=='broom')) or (mount==true and (p.travel=='mount' or s.travel=='mount'))))) or (p.travel=='broom' and s.travel=='broom' and p.flight.actor~=s.flight.actor) or (p.travel=='mount' and s.travel=='mount' and not Mount.same(p,s)) then f.metres=0; f.seconds=0; f.arrival=0; return nil end
  -- A verified mount/dismount does not add distance, but a short landing may preserve the trip.
  if transition then f.arrival=0; return nil end
  if step>=10 and wall>0 then f.metres=f.metres+step/100; f.seconds=f.seconds+wall end
  if s.travel=='foot' and p.travel=='foot' and live==true and F.arrival_candidate(t,s,target) and F.arrival_candidate(t,p,target) and f.metres>=30 and f.seconds>=15 then
    f.arrival=f.arrival+wall
  else f.arrival=0 end
  if f.arrival>=6 then
    local suffix=(t.ordinal or 1)>1 and (':'..t.ordinal) or ''
    return {id='field_done:'..t.day..suffix,kind='field_done',day=t.day,minute=s.clock.minute,reason=t.target,spell=t.map,activity=t.activity,npc=t.npc,amount=math.min(100000,math.floor(f.metres)),score=math.min(100000,math.floor(f.seconds))}
  end
end
return F
