-- Rolling seven-day projects joining independent verified gameplay outcomes.
-- Rewards remain in Living Hogwarts, never credited to the vanilla wallet.
local P={}
P.order={'scholar','apothecary','explorer','society','restoration','sanctuary'}
P.specs={
  scholar={name='Учебный проект',days=2,points=5,goals={{id='grades',label='Зачёты по разным предметам',need=2},{id='practicals',label='Практикумы разных дисциплин',need=2}}},
  apothecary={name='Заказ аптекаря',days=2,career='potions',goals={{id='ingredients',label='Разные собранные ингредиенты',need=3},{id='potions',label='Разные полученные зелья',need=2},{id='sales',label='Разные проданные товары',need=2}}},
  explorer={name='Исследовательская экспедиция',days=2,career='explorer',goals={{id='landmarks',label='Разные достигнутые ориентиры',need=3},{id='flight',label='Подтверждённые отрезки полёта',need=2}}},
  society={name='Школьные связи',days=2,goals={{id='meetings',label='Состоявшиеся встречи с разными знакомыми',need=2},{id='shared',label='Разные совместные занятия',need=2}}},
  restoration={name='Восстановление окрестностей',days=3,career='artificer',goals={{id='repairs',label='Разные восстановленные предметы',need=5},{id='jobs',label='Поручения мастера',need=3}}},
  sanctuary={name='Забота о виварии',days=3,career='beasts',goals={{id='care',label='Завершённый уход за разными существами',need=3},{id='species',label='Разные виды с собранными материалами',need=2}}}
}
local function count(t) local n=0 for _ in pairs(t or {}) do n=n+1 end return n end
local function int(n,a,b) return type(n)=='number' and n==math.floor(n) and n>=a and n<=b end
local function id(job,day) return 'project_offer:'..job..':'..day end
local function eligible(s,cfg,job)
  if job=='scholar' then return not s.academy.completed and cfg.school_assessments and cfg.practical_assignments end
  if job=='apothecary' then return cfg.observe_inventory and cfg.observe_crafting and cfg.observe_trade end
  if job=='explorer' then return cfg.field_trips and cfg.observe_flight end
  if job=='society' then return cfg.npc_life and (cfg.observe_life or cfg.observe_stations or cfg.shared_practice or cfg.field_trips) end
  if job=='restoration' then return cfg.repair_jobs and cfg.observe_repairs end
  if job=='sanctuary' then return cfg.care_jobs and cfg.observe_beasts end
end
function P.offers(s,c,cfg)
  local out={}
  for _,job in ipairs(P.order) do
    local old=s.projects[job]
    if eligible(s,cfg,job) and (not old or c.day>old.finish) then
      out[#out+1]={id=id(job,c.day),kind='project_offer',day=c.day,minute=c.minute,subject=job,amount=7}
    end
  end
  return out
end
local function ready(t,spec)
  if not t or t.status~='active' or count(t.days)<spec.days then return false end
  for _,g in ipairs(spec.goals) do if count(t.progress[g.id])<g.need then return false end end
  return true
end
function P.apply(s,e)
  local spec=P.specs[e.subject]
  if not spec or not int(e.minute,0,1439) then return false,'invalid project' end
  local t=s.projects[e.subject]
  if e.kind=='project_offer' then
    if e.amount~=7 or e.id~=id(e.subject,e.day) or (t and e.day<=t.finish) or (e.subject=='scholar' and s.academy.completed) then return false,'project already offered or invalid window' end
    s.projects[e.subject]={id=e.id,start=e.day,start_minute=e.minute,finish=e.day+6,status='active',progress={},days={}}
    return true
  elseif e.kind=='project_done' then
    if not ready(t,spec) or e.day<t.start or e.day>t.finish or (e.day==t.start and e.minute<t.start_minute) or e.reason~=t.id or e.id~='project_done:'..e.subject..':'..t.start or e.amount~=1 then return false,'project evidence incomplete or expired' end
    t.status='done'; t.done_day=e.day
    s.project_completions[e.subject]=(s.project_completions[e.subject] or 0)+1
    local rep='project:'..e.subject
    s.reputation[rep]=math.min(100,(s.reputation[rep] or 0)+5)
    if spec.career then s.career[spec.career]=(s.career[spec.career] or 0)+8 end
    if spec.points then s.points[s.house]=(s.points[s.house] or 0)+spec.points end
    return true
  end
  return false,'unknown project event'
end
local function evidence(e)
  if e.kind=='class_grade' then return 'scholar','grades',e.subject
  elseif e.kind=='assignment_done_v2' then return 'scholar','practicals',e.subject
  elseif e.kind=='forage' then return 'apothecary','ingredients',e.reason
  elseif e.kind=='craft' and e.subject=='potions' then return 'apothecary','potions',e.reason
  elseif e.kind=='trade' and e.npc then return 'apothecary','sales',e.npc
  elseif e.kind=='field_done' then return 'explorer','landmarks',e.spell..':'..e.reason
  elseif e.kind=='flight' then return 'explorer','flight',e.id
  elseif e.kind=='repair' then return 'restoration','repairs',e.reason
  elseif e.kind=='repair_job_done' or e.kind=='repair_route_done' or e.kind=='repair_recovered' then return 'restoration','jobs',e.id
  elseif e.kind=='care_job_done' then return 'sanctuary','care',e.npc
  elseif e.kind=='beast_care' and e.reason=='harvest' then return 'sanctuary','species',e.spell
  elseif e.kind=='meet_done' then return 'society','meetings',e.npc
  elseif (e.kind=='social' or e.kind=='station_meeting') and ({study=true,meal=true,walk=true,relax=true,adventure=true})[e.activity] then return 'society','shared',e.activity
  end
end
P.source=evidence
function P.track(s,e)
  local job,goal,token=evidence(e)
  if not job or not token or not int(e.minute,0,1439) then return end
  local t=s.projects[job]
  if not t or t.status~='active' or e.day<t.start or e.day>t.finish or (e.day==t.start and e.minute<t.start_minute) then return end
  t.progress[goal]=t.progress[goal] or {}
  local p=t.progress[goal]
  local need
  for _,g in ipairs(P.specs[job].goals) do if g.id==goal then need=g.need; break end end
  if not need then return end
  if not p[token] and count(p)<need then p[token]=e.id end
  -- Genuine repeated gameplay on a later day can satisfy the time requirement,
  -- but does not increase unique-objective progress.
  t.days[e.day]=true
end
function P.completions(s,c)
  local out={}
  for _,job in ipairs(P.order) do
    local t=s.projects[job]
    if ready(t,P.specs[job]) and c.day>=t.start and c.day<=t.finish then
      out[#out+1]={id='project_done:'..job..':'..t.start,kind='project_done',day=c.day,minute=c.minute,subject=job,amount=1,reason=t.id}
    end
  end
  return out
end
function P.lines(s,c,cfg)
  local out={cfg.developer_shortcuts and 'Срок: семь игровых дней. Ctrl+F1 — отладочное принятие.' or 'Срок: семь игровых дней с начала соответствующей деятельности.'}
  for _,job in ipairs(P.order) do
    local spec=P.specs[job]; local t=s.projects[job]
    if t and c.day<=t.finish then
      out[#out+1]=spec.name..' · '..(t.status=='done' and 'завершён' or ('дней осталось: '..(t.finish-c.day+1)))
      for _,g in ipairs(spec.goals) do out[#out+1]='  '..g.label..': '..count(t.progress[g.id])..'/'..g.need end
      out[#out+1]='  Дни занятий: '..count(t.days)..'/'..spec.days
    elseif eligible(s,cfg,job) then
      out[#out+1]=spec.name..' · '..(t and t.status=='active' and 'истёк; можно принять заново' or 'доступен')
    end
  end
  return out
end
return P
