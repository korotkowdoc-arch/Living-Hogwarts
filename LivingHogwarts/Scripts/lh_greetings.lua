-- A native request being accepted does not prove a greeting or consent.
local R={}
function R.new() return {last={},auto={}} end
function R.reset(s) s.last={}; s.auto={}; s.auto_day=nil end
function R.request(s,c,recent,allow,wall,dispatch)
  if not c or not recent or type(recent.npc)~='string' or type(recent.stamp)~='number' or not allow or allow[recent.npc]~=true then return false,'Нет разрешённого собеседника' end
  if c.stamp<recent.stamp or c.stamp-recent.stamp>5 then return false,'Сначала взаимодействуй с персонажем' end
  local t=s.last[recent.npc]
  if t and (wall<t or wall-t<30) then return false,'Слишком скоро для повторного приветствия' end
  if dispatch(recent.npc)~=true then return false,'Персонаж сейчас недоступен для приветствия' end
  s.last[recent.npc]=wall
  return true,'Игровой запрос приветствия принят; реакция не подтверждена'
end
-- Once per personal plan/day; failed dispatch is throttled and bounded.
function R.auto(s,c,npc,allow,wall,dispatch)
  if not c or type(npc)~='string' or not allow or allow[npc]~=true or type(wall)~='number' then return false end
  if s.auto_day~=c.day then s.auto_day=c.day; s.auto={} end
  local a=s.auto[npc] or {attempts=0}; s.auto[npc]=a
  if a.accepted or a.attempts>=3 or (a.wall and (wall<a.wall or wall-a.wall<30)) then return false end
  local last=s.last[npc]
  if last and (wall<last or wall-last<30) then return false end
  a.attempts=a.attempts+1; a.wall=wall
  if dispatch(npc)~=true then return false end
  a.accepted=true; s.last[npc]=wall
  return true
end
return R
