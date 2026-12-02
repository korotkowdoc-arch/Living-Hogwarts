-- Explicit native requests only. A successful dispatch is not a confirmed pose.
local F={}
function F.new() return {} end
function F.reset(s) s.request=nil; s.owned=nil end
local function same(a,b) return a and b and a.actor==b.actor and a.map==b.map end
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
      if r.target.kind=='bed' then return view.asleep==true and 'Сон подтверждён' or 'Кровать занята; сон пока не подтверждён' end
      return 'Занятие места подтверждено; поза не проверена'
    elseif r.mode=='exit' and view and view.key~=r.target.key then
      F.reset(s); return view.key==false and 'Выход с места подтверждён' or 'Игровая станция изменилась'
    elseif now-r.at>=20 then
      s.request=nil
      return 'Подтверждение взаимодействия не получено; автоматического повтора нет'
    end
  elseif s.owned and view and (not same(view,s.owned) or view.key~=s.owned.key) then
    s.owned=nil
  end
end
return F
