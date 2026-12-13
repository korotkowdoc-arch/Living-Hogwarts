-- Shared deterministic calendar for lessons and personal scheduling.
local M={}
M.lessons={
 [1]={{540,600,'potions','Зельеварение'},{660,720,'defence','Защита от тёмных искусств'}},
 [2]={{540,600,'charms','Заклинания'},{660,720,'herbology','Травология'}},
 [3]={{540,600,'transfiguration','Трансфигурация'},{840,900,'beasts','Уход за магическими существами'}},
 [4]={{540,600,'potions','Зельеварение'},{660,720,'charms','Заклинания'}},
 [5]={{540,600,'defence','Защита от тёмных искусств'},{660,720,'herbology','Травология'},{1260,1320,'astronomy','Астрономия'}}}
function M.for_day(day,state)
  if not state or not state.academy or state.academy.completed then return {} end
  return M.lessons[(day+3)%7] or {}
end
return M
