-- A native request being accepted does not prove a greeting or consent.
local R={}
function R.new() return {last={}} end
function R.reset(s) s.last={} end
function R.request(s,c,recent,allow,wall,dispatch)
  if not c or not recent or type(recent.npc)~='string' or type(recent.stamp)~='number' or not allow or allow[recent.npc]~=true then return false,'Нет разрешённого собеседника' end
  if c.stamp<recent.stamp or c.stamp-recent.stamp>5 then return false,'Сначала взаимодействуй с персонажем' end
  local t=s.last[recent.npc]
  if t and (wall<t or wall-t<30) then return false,'Слишком скоро для повторного приветствия' end
  if dispatch(recent.npc)~=true then return false,'Персонаж сейчас недоступен для приветствия' end
  s.last[recent.npc]=wall
  return true,'Игровой запрос приветствия принят; реакция не подтверждена'
end
return R
