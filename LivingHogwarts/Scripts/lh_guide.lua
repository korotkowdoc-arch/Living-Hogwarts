-- Read-only pages rendered by the native Phoenix popup, not a separate overlay.
local Core=require('lh_core')
local School=require('lh_school')
local Life=require('lh_life')
local Field=require('lh_field')
local RepairJobs=require('lh_repair_jobs')
local CareJobs=require('lh_care_jobs')
local G={}
local Contracts=require('lh_contracts')
local NPC=require('lh_npc')
local Terms=require('lh_terms')
local Bonds=require('lh_bonds')
local Classwork=require('lh_classwork')
local Projects=require('lh_projects')
local Mastery=require('lh_mastery')
local Travel=require('lh_travel')
local Wages=require('lh_wages')
local Routines=require('lh_routines')
local Lumos=require('lh_lumos')
local Utility=require('lh_utility')
local subjects={{'charms','Заклинания'},{'defence','Защита'},{'transfiguration','Трансфигурация'},{'potions','Зельеварение'},{'herbology','Травология'},{'beasts','Уход за существами'},{'astronomy','Астрономия'}}
local careers={{'potions','Зельевар'},{'herbology','Травник'},{'beasts','Смотритель существ'},{'trade','Торговец'},{'forage','Сборщик'},{'explorer','Исследователь'},{'flight','Полёты'},{'artificer','Мастер восстановления'}}
local names={interaction='Взаимодействие',dialogue='Выбор реплики',walk='Прогулка',study='Практика в компании',adventure='Полевое приключение',meal='Трапеза',help='Помощь',conflict='Конфликт',meeting='Запланированная встреча',station_meeting='Совместное время у игровой станции',relax='Совместный отдых',kindness='Доброжелательная реплика',insult='Оскорбление',apology='Извинение',interest='Выражен личный интерес',withdraw='Отказ от личного интереса'}
local function count(t) local n=0 for _ in pairs(t or {}) do n=n+1 end return n end
local function time(m) return string.format('%02d:%02d',math.floor(m/60),m%60) end
local function label(cfg,id) return (cfg.npc_labels or {})[id] or id end
local function page(title,lines) return {title=title,body=table.concat(lines,'\n')} end
function G.pages(s,c,identity,cfg,npc_lines,wallet)
  local pages={}
  local l=Core.active(c,s); local next_l,offset=Core.next_lesson(c,s)
  local today={c.date..'   '..time(c.minute),identity.name,'Баллы факультета: '..s.points[s.house],
    l and ('Сейчас: '..l[4]) or ('Сейчас: '..Life.period(c)),
    next_l and ('Следующее: '..next_l[4]..' '..time(next_l[1])..' (+ '..offset..' дн.)') or (s.academy.completed and 'Учебная программа окончена: свободный день' or 'Занятий нет')}
  local meal=0
  for _,p in ipairs({'breakfast','lunch','dinner','snack'}) do meal=meal+(s.meal_periods[c.day..':'..p] or 0) end
  today[#today+1]='Завершённые анимации еды: '..meal
  today[#today+1]='Подтверждённый расход еды сегодня: '..(s.food_daily[c.day] or 0)..' ед.'
  today[#today+1]='Отдых: '..(s.routine[c.day..':rest'] and 'зафиксирован' or 'не зафиксирован')
  if s.bed_sleeps[c.day] then today[#today+1]='Сон в своей кровати: не менее 60 непрерывно наблюдавшихся игровых минут' end
  if cfg.experimental_sleep_recovery then today[#today+1]='Восстановление здоровья во сне: до 10% максимума, только с привязанным профилем.' end
  if s.home_waits[c.day] then today[#today+1]='Ожидание до утра: '..s.home_waits[c.day]..' мин (не сон)' end
  for _,kind in ipairs({{'library','Время у учебной станции'},{'dining','Время у обеденной станции'},{'lounge','Отдых на мебели'}}) do
    if s.station_days[c.day..':'..kind[1]] then today[#today+1]=kind[2]..': отмечено' end
  end
  local t=Field.active(s,c)
  today[#today+1]=t and ('Поручение: '..t.target) or 'Полевых поручений нет'
  pages[#pages+1]=page('Школьный дневник',today)
  local lesson={}
  for _,sub in ipairs(subjects) do
    local q=School.exam_status(s,sub[1])
    local prefix=c.day..':'..sub[1]..':'
    local current=''
    for k,v in pairs(s.assignments) do
      if k:sub(1,#prefix)==prefix then current=v=='done' and ' | зачтено' or ' | открыто' end
    end
    lesson[#lesson+1]=sub[2]..': XP '..q.xp..', уровень '..Core.level(s,sub[1])..current
    if sub[1]~='astronomy' then lesson[#lesson+1]='  Квалификация '..q.tier..'/3, практикумы '..q.days..'/'..math.min(9,q.required_days) end
  end
  if s.academy.completed then lesson[#lesson+1]=cfg.developer_shortcuts and 'Ctrl+F7 — отладочное принятие свободных практикумов.' or 'Свободные практикумы начинаются при реальной практике.' end
  lesson[#lesson+1]='Изучено созвездий: '..count(s.constellations)
  pages[#pages+1]=page('Учёба и мастерство',lesson)
  local mastery=Mastery.lines(s)
  mastery[#mastery+1]=cfg.experimental_magic_mastery and 'Экспериментальный нативный коэффициент включён (не в дуэлях).' or 'Нативное влияние на перезарядку отключено.'
  if cfg.experimental_individual_cooldowns then mastery[#mastery+1]=cfg.experimental_magic_mastery and 'Индивидуальные эффекты блокируются общим коэффициентом.' or 'Индивидуальные эффекты: только настроенные игровые чары, один подтверждённый результат на применение.' end
  local rr,rd,rt=Utility.rank(s,'revelio'); local sr,sd,st=Utility.rank(s,'disillusionment')
  mastery[#mastery+1]='Ревелио: '..rt..' подтверждённых волн за '..rd..' дней | ранг '..rr..'/3'..(cfg.experimental_revelio_range and ' | экспериментальная дальность +'..(10*rr)..'%' or '')
  mastery[#mastery+1]='Дезиллюминационное заклинание: '..sd..' дней скрытных перемещений | ранг '..sr..'/3'
  mastery[#mastery+1]='Люмос: '..s.lumos_total..' дней практики | ранг '..Lumos.rank(s)..'/3'..(cfg.experimental_lumos_radius and ' | экспериментальный радиус света +'..(10*Lumos.rank(s))..'%' or '')
  if cfg.developer_shortcuts and cfg.experimental_lumos_radius and cfg.lumos_manual_mode then mastery[#mastery+1]='Ctrl+L — обычный / усиленный Люмос при активном свете и открытом ранге.' end
  local rr,rd,rt=Mastery.repair_rank(s)
  mastery[#mastery+1]='Репаро: '..rr..'/3 | восстановлений '..rt..' | дней практики '..rd..' (без изменения нативной силы)'
  pages[#pages+1]=page('Мастерство заклинаний',mastery)
  if cfg.school_assessments then
    local assessment=Classwork.lines(s,c,subjects)
    for _,sub in ipairs(subjects) do local v=s.supervised[c.day..':'..sub[1]]; if v then assessment[#assessment+1]=sub[2]..': результат в присутствии '..label(cfg,v.npc) end end
    if cfg.developer_shortcuts and cfg.experimental_teacher_dialogue then assessment[#assessment+1]='F11 — доступный авторский учебный диалог рядом с преподавателем.' end
    pages[#pages+1]=page('Зачёты и оценки',assessment)
  end
  if cfg.academic_programme then pages[#pages+1]=page('Учебная программа',Terms.lines(s,c,cfg)) end
  if cfg.developer_shortcuts and cfg.school and cfg.school.experimental_navigation then pages[#pages+1]=page('Дорога на занятие',{'F7 — маршрут к точному игровому ориентиру кабинета.','Маршрут создаётся только при однозначном совпадении и отсутствии другого пути.'}) end
  local relations={}
  for id,r in pairs(s.relationships) do
    local last=r.memory[#r.memory]
    relations[#relations+1]={id=id,r=r,day=last and last.day or 0}
  end
  table.sort(relations,function(a,b)
    if a.day~=b.day then return a.day>b.day end
    if a.r.trust~=b.r.trust then return a.r.trust>b.r.trust end
    return a.id<b.id
  end)
  if #relations==0 then pages[#pages+1]=page('Знакомые и друзья',{'Пока нет подтверждённых взаимодействий.'}) end
  for i=1,#relations,4 do
    local lines={}
    for j=i,math.min(i+3,#relations) do
      local a=relations[j]; local r=a.r; local last=r.memory[#r.memory]
      local rank=r.trust>=25 and 'близкий друг' or r.trust>=10 and 'друг' or r.trust>=2 and 'знакомый' or 'встречались'
      lines[#lines+1]=label(cfg,a.id)..' — '..rank..' ('..r.trust..')'
      lines[#lines+1]=last and ('  Последнее: '..(names[last.activity] or last.activity)) or '  Нет событий'
      local days,kinds=Bonds.history(r)
      lines[#lines+1]='  Совместные дни: '..days..' | Занятия: '..kinds..(r.interest and ' | Личный интерес игрока' or '')
    end
    pages[#pages+1]=page('Знакомые и друзья',lines)
  end
  local work={}
  for _,x in ipairs(careers) do work[#work+1]=x[2]..': ранг '..Core.career_rank(s,x[1])..' | XP '..(s.career[x[1]] or 0) end
  work[#work+1]='Продажи: '..s.trade_count..' | Виды товаров: '..count(s.sold_items)
  work[#work+1]='Виды покупок: '..count(s.purchases)..' | Сбора: '..count(s.foraged)
  work[#work+1]='Посещённые ориентиры: '..count(s.landmarks)
  work[#work+1]='Полёты: '..s.flight.metres..' м'
  work[#work+1]='Разных восстановленных объектов: '..count(s.repairs)
  if cfg.repair_jobs then
    local job=RepairJobs.current(s,c); local first=s.repair_jobs[c.day]; local route=s.repair_routes[c.day]
    local done=(first and first.status=='done' and 1 or 0)+(route and route.count or 0)
    work[#work+1]='Восстановление: '..done..'/3 | '..(job and 'ожидается обычное Репаро на выбранном предмете' or (cfg.developer_shortcuts and 'F12 — отладочный поиск.' or 'Обычное Репаро учитывается автоматически.'))
  end
  if cfg.care_jobs then work[#work+1]=CareJobs.lines(s,c,cfg) end
  work[#work+1]='События мира, отмеченные рядом: '..count(s.world_events)
  if cfg.developer_shortcuts and cfg.experimental_world_event_routes then work[#work+1]='F9 — путь к ближайшему недавно загруженному событию, если маршрут свободен.' end
  if cfg.broom_courses then
    local r=s.broom_courses[c.day]
    work[#work+1]=r and ('Учебные полёты: '..r.count..'/3, лучшее время '..r.best..' сек.') or (cfg.developer_shortcuts and 'Учебные полёты: F4 — отладочный маршрут.' or 'Учебные трассы: штатные точки старта ещё не созданы.')
  end
  pages[#pages+1]=page('Профессии и исследования',work)
  if cfg.observe_journeys then pages[#pages+1]=page('Путевой журнал',Travel.lines(s)) end
  if cfg.broom_courses then
    local races={cfg.developer_shortcuts and 'F4 на метле — отладочный маршрут на время.' or 'Лётные трассы требуют авторских игровых точек старта.'}
    local rows={}; for _,r in pairs(s.broom_records) do rows[#rows+1]=r end
    table.sort(rows,function(a,b) if a.start~=b.start then return a.start<b.start end return a.map..a.a..a.b..a.c<b.map..b.a..b.b..b.c end)
    for i=1,math.min(10,#rows) do local r=rows[i]; races[#races+1]=r.start..' → '..r.a..' → '..r.b..' → '..r.c..' | рекорд '..r.best..' сек. | попыток '..r.count end
    pages[#pages+1]=page('Лётные соревнования',races)
  end
  local ledger={'Подтверждённые продажи сегодня: '..(s.trade_daily_count[c.day] or 0),'Выручка сегодня: '..(s.trade_daily[c.day] or 0)}
  local total=0; local vendors={}
  for vendor,amount in pairs(s.trade) do total=total+amount; vendors[#vendors+1]={id=vendor,amount=amount} end
  ledger[#ledger+1]='Выручка за всё время: '..total
  table.sort(vendors,function(a,b) if a.amount~=b.amount then return a.amount>b.amount end return a.id<b.id end)
  for i=1,math.min(5,#vendors) do ledger[#ledger+1]=vendors[i].id..': '..vendors[i].amount end
  local currency=type(cfg.currency)=='table' and cfg.currency.item
  if type(currency)=='string' then
    currency=currency:lower()
    ledger[#ledger+1]='Списания при покупках сегодня: '..((s.expense_daily[currency] or {})[c.day] or 0)
    ledger[#ledger+1]='Списания при покупках всего: '..(s.expenses[currency] or 0)
    ledger[#ledger+1]='Текущий остаток указанного предмета: '..(wallet~=nil and tostring(wallet) or 'недоступен')
  end
  ledger[#ledger+1]='Выручка из событий продажи; списания и остаток из указанного предмета. Не чистая прибыль.'
  pages[#pages+1]=page('Торговый журнал',ledger)
  local field={}
  if t then
    field[#field+1]='Цель: '..t.target
    field[#field+1]='Начальная дистанция: '..t.distance..' м'
    field[#field+1]=t.npc and ('Спутник: '..label(cfg,t.npc)) or 'Самостоятельное поручение'
    local transport=not t.npc and ((cfg.broom_field_trips and ' / на метле' or '')..(cfg.mount_field_trips and ' / на ездовом существе' or '')) or ''
    field[#field+1]='Доберись пешком'..transport..', спешься и побудь у ориентира.'
  elseif s.field_daily[c.day] and not s.academy.completed and (not cfg.school_expeditions or (s.field_counts[c.day] or 0)>=3) then field[#field+1]='Сегодняшнее поручение выполнено.'
  else field[#field+1]=cfg.developer_shortcuts and 'Нет активного поручения. Ctrl+F5 — отладочный запуск.' or 'Нет активного полевого поручения.' end
  field[#field+1]='Посещено целей сегодня: '..(s.field_counts[c.day] or 0)..(cfg.school_expeditions and not s.academy.completed and '/3' or '')
  if cfg.school_expeditions and not s.academy.completed then
    field[#field+1]=cfg.auto_expedition_legs and 'Учебная экспедиция: следующий доступный участок выбирается после прибытия автоматически, если состав участников не изменился.' or 'Следующий участок — через авторский игровой диалог.'
  end
  if s.academy.completed then field[#field+1]='Свободные экспедиции: новая цель после каждой завершённой, без повторного зачёта того же места за день.' end
  if cfg.developer_shortcuts then field[#field+1]='Ctrl+F3 — отладочная отмена.' end
  if cfg.developer_shortcuts and cfg.experimental_field_navigation then field[#field+1]='Ctrl+F5 при активном поручении — запросить путь, если другой маршрут не задан.' end
  field[#field+1]='Все данные дневника относятся к Living Hogwarts.'
  pages[#pages+1]=page('Полевые поручения',field)
  pages[#pages+1]=page('Рабочие задания дня',Contracts.status(s,c,cfg))
  pages[#pages+1]=page('Заработок',Wages.lines(s,c,cfg.experimental_native_wages,cfg.developer_shortcuts))
  if cfg.npc_life and cfg.persistent_npc_routines then pages[#pages+1]=page('Привычки знакомых',Routines.lines(s,c,cfg.npc_labels)) end
  if cfg.experimental_npc_activities then
    local lines={'Физические занятия разрешённых учеников у настроенных станций. Запрос не равен выполнению; подтверждение требует фактического занятия места.'}
    local rows={}; for k,t in pairs(s.npc_tasks) do if k:match('^'..c.day..':') then rows[#rows+1]=label(cfg,k:match('^%d+:(.+)$'))..': '..t.activity..' | '..(t.status=='observed' and 'занятие места подтверждено' or 'запрос записан') end end
    table.sort(rows); for i=1,math.min(10,#rows) do lines[#lines+1]=rows[i] end
    pages[#pages+1]=page('Занятия учеников',lines)
  end
  if cfg.weekly_projects then pages[#pages+1]=page('Долгосрочные проекты',Projects.lines(s,c,cfg)) end
  if npc_lines then
    if cfg.developer_shortcuts and cfg.experimental_npc_navigation then npc_lines[#npc_lines+1]='F8 — путь к текущему месту участника встречи или ближайшего свободного знакомого.' end
    pages[#pages+1]=page('Знакомые поблизости',npc_lines)
    local plans=NPC.meetings(s,c,cfg); plans[#plans+1]=cfg.developer_shortcuts and 'Отладка: F5 — тип, Ctrl+F10 — план, Shift+F10 — отмена.' or 'Приглашения и отмена — через подтверждённые варианты штатного диалога.'
    if cfg.experimental_meeting_companions then plans[#plans+1]='Сопровождение: для разрешённых знакомых при личном плане прогулки, учёбы или путешествия. Сопровождение зависит от доступности NPC.' end
    pages[#pages+1]=page('Встречи',plans)
  end
  return pages
end
function G.next(s,c,identity,cfg,index,npc_lines,wallet)
  local pages=G.pages(s,c,identity,cfg,npc_lines,wallet)
  local i=(index or 0)%#pages+1
  local p=pages[i]
  local hint=cfg.developer_shortcuts and 'Закрой окно; Ctrl+F4 — следующая страница.' or ''
  if cfg.gamepad_guide and cfg.gamepad_guide.enabled then hint=hint..' Или удерживай настроенную комбинацию геймпада.' end
  return {title=p.title..'  '..i..'/'..#pages,body=p.body..'\n\n'..hint},i
end
return G
