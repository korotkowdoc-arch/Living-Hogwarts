-- Explicit native requests only. A successful dispatch is not a confirmed pose.
local F={}
function F.new() return {} end
function F.reset(s) s.request=nil; s.owned=nil; s.sleep_confirmed=nil end
local function same(a,b) return a and b and a.actor==b.actor and a.map==b.map end
-- Native predicates are passed as booleans. Unknown never enables automatic dispatch.
function F.action(entry,flags,automatic)
  if entry==false then return nil end
  if type(entry)=='table' then
    if entry.kind=='bed' and flags.bed==true and flags.own==true and entry.action==143 then return entry end
    if entry.kind=='seat' and flags.chair==true and flags.sit==true and (entry.action==146 or entry.action==147 or entry.action==117) then return entry end
    if entry.kind=='study' and flags.bed==false and flags.library==true and type(entry.action)=='number' and entry.action==math.floor(entry.action) and entry.action>=1 and entry.action<=1000 then return entry end
    if entry.kind=='meal' and flags.bed==false and flags.dining==true and type(entry.action)=='number' and entry.action==math.floor(entry.action) and entry.action>=1 and entry.action<=1000 then return entry end
    return nil
  end
  if automatic~=true then return nil end
  if flags.bed==true and flags.own==true then return {kind='bed',action=143} end
  if flags.bed==false and flags.library==true and type(flags.study_action)=='number' and flags.study_action==math.floor(flags.study_action) and flags.study_action>=1 and flags.study_action<=1000 then return {kind='study',action=flags.study_action} end
  if flags.bed==false and flags.dining==true and type(flags.meal_action)=='number' and flags.meal_action==math.floor(flags.meal_action) and flags.meal_action>=1 and flags.meal_action<=1000 then return {kind='meal',action=flags.meal_action} end
  if flags.bed==false and flags.chair==true and flags.sit==true then return {kind='seat',action=146} end
end
function F.choose(rows,expected)
  local best,second
  for _,row in ipairs(rows) do
    if not expected or (row.key==expected.key and row.index==expected.index and row.action==expected.action and row.kind==expected.kind and row.name==expected.name) then
      if not best or row.distance<best.distance then second,best=best,row
      elseif not second or row.distance<second.distance then second=row end
    end
  end
  if best and second and second.distance-best.distance<30 then return nil end
  return best
end
function F.press(s,view,selection,now,enter,leave)
  if not view then return 'Состояние мебели недоступно' end
  if s.request then return 'Дождись завершения текущего действия' end
  if s.owned then
    if not same(s.owned,view) or view.key~=s.owned.key then
      s.owned=nil; return 'Предыдущее место больше не занято'
    end
    if leave(s.owned)~=true then return 'Игра не приняла запрос выхода' end
    s.request={mode='exit',at=now,target=s.owned}
    return 'Запрошен выход с места'
  end
  if view.key~=false or not selection or not same(view,selection) then return 'Нет подходящего свободного действия' end
  if enter(selection)~=true then return 'Игра не приняла запрос взаимодействия' end
  s.request={mode='enter',at=now,target=selection}
  return 'Запрошено взаимодействие с мебелью'
end
function F.poll(s,view,now)
  local r=s.request
  if r then
    if view and not same(view,r.target) then F.reset(s); return end
    if r.mode=='enter' and view and view.key==r.target.key then
      s.owned=r.target; s.request=nil
      if r.target.kind=='bed' then s.sleep_confirmed=view.asleep==true; return s.sleep_confirmed and 'Сон подтверждён' or 'Кровать занята; сон пока не подтверждён' end
      if r.target.kind=='study' then return 'Учебное место занято; результат учитывается по фактическому времени занятия' end
      if r.target.kind=='meal' then return 'Обеденное место занято; приём пищи требует отдельного подтверждения' end
      return 'Занятие места подтверждено; поза не проверена'
    elseif r.mode=='exit' and view and view.key~=r.target.key then
      F.reset(s); return view.key==false and 'Выход с места подтверждён' or 'Игровая станция изменилась'
    elseif now-r.at>=20 then
      s.request=nil
      return 'Подтверждение взаимодействия не получено; автоматического повтора нет'
    end
  elseif s.owned and view and (not same(view,s.owned) or view.key~=s.owned.key) then
    s.owned=nil; s.sleep_confirmed=nil
  elseif s.owned and view and s.owned.kind=='bed' and not s.sleep_confirmed and view.asleep==true then
    s.sleep_confirmed=true; return 'Сон подтверждён'
  end
end
return F
