-- Practical class assessment. Evidence must follow a verified gameplay event
-- immediately, during the scheduled lesson, inside the actual classroom.
-- No teacher dialogue, vanilla grade, or school quest is fabricated.
local A={}
local Zones=require('lh_zones')
local function key(day,subject) return day..':'..subject end
local function int(n,a,b) return type(n)=='number' and n==math.floor(n) and n>=a and n<=b end
local function subject_token(e)
  if e.kind=='spell' and (e.subject=='charms' or e.subject=='defence' or e.subject=='transfiguration') and e.spell~='avada_kedavra' and e.spell~='crucio' and e.spell~='imperio' then return e.subject,e.spell end
  if e.kind=='craft' and (e.subject=='potions' or e.subject=='herbology') then return e.subject,e.reason end
  if e.kind=='beast_care' then return 'beasts',e.npc end
  if e.kind=='astronomy' then return 'astronomy',e.reason end
end
A.source=subject_token
local function required(subject) return subject=='astronomy' and 1 or 2 end
local function count(t) local n=0 for _ in pairs(t or {}) do n=n+1 end return n end
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<100000000 end
function A.in_room(snap,subject,school)
  if not snap or not school or snap.travel~='foot' or snap.combat~=false or snap.asleep~=false then return false end
  local z=school.zones and school.zones[subject]
  local p=snap.pos
  if z and p and z.map==snap.map and finite(p.x) and finite(p.y) and finite(p.z) and finite(z.x) and finite(z.y) and finite(z.z) and finite(z.radius) and z.radius>0 and finite(z.height) and z.height>0 then
    if (p.x-z.x)^2+(p.y-z.y)^2<=z.radius^2 and math.abs(p.z-z.z)<=z.height then return true end
  end
  return school.auto_regions==true and snap.room and snap.room.key~=nil and Zones.subject(snap.room.name,school.region_labels)==subject or false
end
function A.track(s,e)
  local sub,token=subject_token(e)
  -- Only the immediately preceding committed event can be the source.
  s.class_source=sub and token and {id=e.id,subject=sub,token=token,day=e.day,minute=e.minute} or nil
end
function A.evidence(s,e,c,snap,lesson,school)
  local sub,token=subject_token(e)
  if not sub or not token or not c or not lesson or lesson[3]~=sub or e.day~=c.day or e.minute~=c.minute or not snap or not snap.clock or snap.clock.stamp~=c.stamp or not A.in_room(snap,sub,school) then return nil end
  local k=key(c.day,sub); local p=s.classwork[k] or {}
  if s.class_grades[k] or p[token] or count(p)>=required(sub) then return nil end
  return {id='classwork:'..k..':'..(count(p)+1),kind='classwork',day=c.day,minute=c.minute,subject=sub,reason=e.id,spell=token}
end
function A.grade(s,c,subject)
  local k=key(c.day,subject)
  local p=s.presence[k]
  if s.class_grades[k] or not int(p,10,60) or count(s.classwork[k])<required(subject) then return nil end
  local score=70+math.floor(math.min(p,30))
  return {id='class_grade:'..k,kind='class_grade',day=c.day,minute=c.minute,subject=subject,score=score}
end
function A.apply(s,e,lesson)
  local k=key(e.day,e.subject)
  if e.kind=='classwork' then
    local source=s.class_source
    local p=s.classwork[k] or {}
    if not lesson or lesson[3]~=e.subject or not source or source.id~=e.reason or source.subject~=e.subject or source.token~=e.spell or source.day~=e.day or source.minute~=e.minute or p[e.spell] or s.class_grades[k] or count(p)>=required(e.subject) then return false,'invalid classroom evidence' end
    p[e.spell]=e.reason; s.classwork[k]=p
  elseif e.kind=='class_grade' then
    local grade=A.grade(s,{day=e.day,minute=e.minute},e.subject)
    if not grade or grade.score~=e.score or not int(e.minute,0,1439) then return false,'class assessment requirements not met' end
    s.class_grades[k]=e.score
    s.xp[e.subject]=(s.xp[e.subject] or 0)+2
    s.points[s.house]=(s.points[s.house] or 0)+2
  else return false,'unknown classroom event' end
  return true
end
function A.lines(s,c,subjects)
  local out={'Зачёт Living Hogwarts: посещение от 10 минут и подтверждённые результаты именно в кабинете во время занятия.'}
  for _,sub in ipairs(subjects) do
    local k=key(c.day,sub[1]); local n=count(s.classwork[k]); local p=s.presence[k] or 0
    local sum,total=0,0
    for id,score in pairs(s.class_grades) do
      local day,subject=id:match('^(%d+):(.+)$')
      day=tonumber(day)
      if subject==sub[1] and day and day<=c.day and day>=c.day-6 then sum=sum+score; total=total+1 end
    end
    out[#out+1]=sub[2]..': '..p..' мин, '..n..'/'..required(sub[1])..' результатов'..(s.class_grades[k] and (' | зачёт '..s.class_grades[k]..'/100') or '')..(total>0 and (' | средний за 7 дней '..math.floor(sum/total)) or '')
  end
  return out
end
return A
