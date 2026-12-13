-- A specific, loaded sanctuary animal, not generic simulated care.
local C={}
local function id(v) return type(v)=='string' and #v<=60 and v:match('^[%w_:%-%.]+$')~=nil end
local function int(n,a,b) return type(n)=='number' and n==math.floor(n) and n>=a and n<=b end
function C.choose(s,c,rows)
  if s.care_jobs[c.day] then return nil end
  local counts={}
  for _,v in ipairs(rows or {}) do if id(v.uid) then counts[v.uid]=(counts[v.uid] or 0)+1 end end
  local best
  for _,v in ipairs(rows or {}) do
    if id(v.uid) and counts[v.uid]==1 and id(v.species) and v.sanctuary==true and type(v.distance)=='number' and v.distance>=0 and v.distance<=25 and not s.beast_care[c.day..':'..v.uid..':feed'] and not s.beast_care[c.day..':'..v.uid..':brush'] and (not best or v.distance<best.distance or v.distance==best.distance and v.uid<best.uid) then best=v end
  end
  if not best then return nil end
  return {id='care_job:'..c.day,kind='care_job',day=c.day,minute=c.minute,npc=best.uid,spell=best.species},best
end
function C.from_effect(s,e)
  if e.kind~='beast_care' or (e.reason~='feed' and e.reason~='brush') or not id(e.npc) or not id(e.spell) or s.care_jobs[e.day] or s.beast_care[e.day..':'..e.npc..':feed'] or s.beast_care[e.day..':'..e.npc..':brush'] then return nil end
  return {id='care_job:'..e.day,kind='care_job',day=e.day,minute=e.minute,npc=e.npc,spell=e.spell}
end
function C.track(s,e)
  local t=s.care_jobs[e.day]
  if not t or t.status~='open' or e.kind~='beast_care' or e.npc~=t.npc or e.spell~=t.species or e.minute<t.minute then return end
  if e.reason=='feed' or e.reason=='brush' then t[e.reason]=e.id end
end
function C.done(s,c)
  local t=s.care_jobs[c.day]
  if t and t.status=='open' and t.feed and t.brush and c.minute>=t.minute then
    return {id='care_job_done:'..c.day,kind='care_job_done',day=c.day,minute=c.minute,npc=t.npc,spell=t.species,reason=t.feed,activity=t.brush}
  end
end
function C.apply(s,e)
  if not id(e.npc) or not id(e.spell) or not int(e.minute,0,1439) then return false,'invalid care job' end
  local t=s.care_jobs[e.day]
  if e.kind=='care_job' then
    if t or e.id~='care_job:'..e.day or s.beast_care[e.day..':'..e.npc..':feed'] or s.beast_care[e.day..':'..e.npc..':brush'] then return false,'care already assigned or completed' end
    s.care_jobs[e.day]={npc=e.npc,species=e.spell,minute=e.minute,status='open'}
  elseif e.kind=='care_job_done' then
    if not t or t.status~='open' or t.npc~=e.npc or t.species~=e.spell or not t.feed or not t.brush or e.reason~=t.feed or e.activity~=t.brush or e.id~='care_job_done:'..e.day or e.minute<t.minute then return false,'missing two actual care effects' end
    t.status='done'; s.career.beasts=(s.career.beasts or 0)+3
  else return false,'unknown care job' end
  return true
end
function C.hint(t,rows)
  if not t or t.status~='open' then return nil end
  local found
  for _,v in ipairs(rows or {}) do
    if v.uid==t.npc then
      if found then return nil end
      found=v
    end
  end
  if not found or found.species~=t.species or found.sanctuary~=true or type(found.distance)~='number' or found.distance<0 or found.distance>25 then return nil end
  local a=found.angle
  local side=type(a)=='number' and a==a and math.abs(a)<=180 and (math.abs(a)<20 and 'прямо' or a>0 and ('правее '..math.floor(a)..'°') or ('левее '..math.floor(-a)..'°')) or 'ориентир'
  return 'Существо: '..t.species..' #'..t.npc..' | '..math.floor(found.distance)..' м, '..side
end
function C.lines(s,c,cfg)
  local t=s.care_jobs[c.day]
  if not t then return cfg and cfg.developer_shortcuts and 'Ctrl+F1 — отладочный выбор существа.' or 'Покорми или вычеши существо в виварии, чтобы начать уход.' end
  return 'Уход за '..t.species..' #'..t.npc..': '..(t.status=='done' and 'выполнен' or ('кормление '..(t.feed and 'да' or 'нет')..' | вычёсывание '..(t.brush and 'да' or 'нет')))
end
return C
