package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local Core=require('lh_core')
local J=require('lh_journal')
local s=Core.new('ravenclaw')
local function apply(e)
  return Core.apply(s,assert(J.decode(assert(J.encode(e)))))
end
local req={id='npc_task:100:student',kind='npc_task',day=100,minute=730,npc='student',activity='relax',reason='lounge'}
local done={id='npc_task_seen:100:student',kind='npc_task_seen',day=100,minute=735,npc='student',activity='relax',reason='lounge'}
assert(not apply(done))
assert(apply(req)); assert(not apply(req))
assert(apply(done)); assert(not apply(done))
assert(s.npc_tasks['100:student'].status=='observed')
for i=1,3 do
  assert(apply{id='npc_task:100:student'..i,kind='npc_task',day=100,minute=736,npc='student'..i,activity='study',reason='reading'})
end
assert(not apply{id='npc_task:100:student4',kind='npc_task',day=100,minute=740,npc='student4',activity='study',reason='reading'})
assert(apply{id='npc_task:101:student4',kind='npc_task',day=101,minute=740,npc='student4',activity='study',reason='reading'})
print('PASS: NPC task records and daily cap round-trip through LH3')
