-- Living Hogwarts academic programme: explicit start, real results, no vanilla quest edits.
local T={}
T.subjects={'charms','defence','transfiguration','potions','herbology','beasts','astronomy'}
T.names={charms='Заклинания',defence='Защита',transfiguration='Трансфигурация',potions='Зельеварение',herbology='Травология',beasts='Уход за существами',astronomy='Астрономия'}
function T.new() return {start=nil,level=0,passed={},completed=false} end
local function days(t) local n=0 for _ in pairs(t or {}) do n=n+1 end return n end
local function period(stage) return ({[1]=7,[2]=14,[3]=21})[stage] end
function T.report(s,c)
  local t=s.academy
  if not t.start then return nil end
  local stage=math.min(3,t.level+1)
  local report={stage=stage,elapsed=c.day-t.start,required=period(stage),subjects={},ready=true}
  if report.elapsed<report.required then report.ready=false end
  for _,sub in ipairs(T.subjects) do
    local actual=0
    if sub=='astronomy' then
      for _,day in pairs(s.constellations) do if day>=t.start and day<=c.day then actual=actual+1 end end
    else
      local seen={}
      for k,v in pairs(s.assignments) do
        local day,subject=k:match('^(%d+):([^:]+):')
        day=tonumber(day)
        if v=='done' and subject==sub and day and day>=t.start and day<=c.day then seen[day]=true end
      end
      actual=days(seen)
    end
    local required=stage
    report.subjects[#report.subjects+1]={id=sub,actual=actual,required=required}
    if actual<required then report.ready=false end
  end
  return report
end
function T.start(s,c)
  if s.academy.start then return nil end
  return {id='academy_start',kind='academy_start',day=c.day,minute=c.minute}
end
function T.advance(s,c)
  local t=s.academy
  if t.completed then return nil end
  local r=T.report(s,c)
  if not r or not r.ready then return nil end
  return {id='academy_term:'..r.stage,kind='academy_term',day=c.day,minute=c.minute,amount=r.stage}
end
function T.apply(s,e)
  local t=s.academy
  if e.kind=='academy_start' then
    if t.start then return false,'programme already started' end
    t.start=e.day; return true
  end
  if not t.start or t.completed or e.amount~=t.level+1 then return false,'invalid academic term' end
  local r=T.report(s,{day=e.day})
  if not r or not r.ready or r.stage~=e.amount then return false,'requirements not met' end
  t.level=e.amount; t.passed[e.amount]=e.day
  if t.level==3 then t.completed=true end
  return true
end
function T.lines(s,c,cfg)
  local t=s.academy
  if not t.start then return {cfg and cfg.developer_shortcuts and 'Учебная программа ещё не начата. Ctrl+F7 — отладочный запуск.' or 'Учебная программа начинается с подтверждённого посещения занятия.'} end
  if t.completed then return {'Авторская программа Living Hogwarts окончена.','Доступны свободные занятия, профессии и путешествия.','Доступные профессиональные занятия учитываются по реальным игровым действиям.','Это не изменение сюжетного статуса героя.'} end
  local r=T.report(s,c)
  local a={'Этап '..r.stage..'/3 · дней '..r.elapsed..'/'..r.required}
  for _,v in ipairs(r.subjects) do a[#a+1]=T.names[v.id]..': '..v.actual..'/'..v.required end
  a[#a+1]=r.ready and 'Готово к зачёту этапа' or 'Продолжай практические занятия'
  return a
end
return T
