package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local A=require('lh_npc_activities')
local a=A.new()
local s={meetings={},npc_tasks={}}
local function snap(w,m)
  return {clock={day=100,minute=m or 730},wall=w,actor='player',map='castle',travel='foot',asleep=false,combat=false}
end
local v=snap(100)
local task={id='rest',npc='student',activity='relax',start=720,finish=840,station='Station castle.seat',action=146,connection=0,duration=20,speed=0}
local allow={student=true}
local target={actor='student_actor',entity='scheduled',key='chair',map='castle'}
assert(not A.select(a,s,v,{task},{}))
assert(not A.due(a,snap(110)))
assert(A.select(a,s,snap(115),{task},allow)==task)
A.defer(a,task,115)
assert(not A.select(a,s,snap(130),{task},allow))
v=snap(175)
assert(A.select(a,s,v,{task},allow)==task)
local e=assert(A.intent(task,v))
assert(A.apply(s,e))
assert(not A.apply(s,e))
A.result(a,task,v,target,true)
assert(not A.select(a,s,snap(190),{task},allow))
assert(not A.poll(a,snap(190,735),{actor=target.actor,entity=target.entity,map=target.map,key='chair',transit=true,waiting=false}))
local confirmation=assert(A.poll(a,snap(195,737),{actor=target.actor,entity=target.entity,map=target.map,key='chair',transit=false,waiting=false}))
assert(A.apply(s,confirmation) and s.npc_tasks['100:student'].status=='observed')
assert(A.confirm(a,confirmation,true))
assert(not A.poll(a,snap(200,738),{actor=target.actor,entity=target.entity,map=target.map,key='chair',transit=false,waiting=false}))
assert(not A.poll(a,snap(205,739),{actor=target.actor,entity=target.entity,map=target.map,key=false,transit=false,waiting=false}))
assert(not a.pending)
assert(not A.select(a,s,snap(220),{task},allow),'persistent request must prevent duplicate')
A.reset(a); s.npc_tasks={}
task.player_station='player_chair'
s.meetings['100:student']={day=100,npc='student',activity='outing',status='planned',start=720,finish=800}
v=snap(300); v.station={key='player_chair',kind='lounge'}
assert(not A.holds_meeting(s,v.clock,{task},allow))
assert(not A.leisure_plan(s,v.clock,allow))
assert(not A.holds_meeting(s,v.clock,{},allow,true))
assert(not A.select(a,s,v,{task},allow),'outing must complete travel before paired station task')
s.meetings['100:student'].stages={travel='walk'}
v.wall=315
assert(A.holds_meeting(s,v.clock,{task},allow))
assert(A.leisure_plan(s,v.clock,allow)==s.meetings['100:student'])
assert(A.holds_meeting(s,v.clock,{},allow,true))
assert(A.auto_plan(s,v.clock,allow,{relax=146},'lounge').activity=='relax')
assert(not A.auto_plan(s,v.clock,allow,{relax=146},'library'))
assert(A.auto_plan(s,v.clock,allow,{study=123},'library').activity=='study')
assert(A.auto_plan(s,v.clock,allow,{meal=123},'dining').activity=='meal')
assert(A.select(a,s,v,{task},allow)==task)
assert(A.apply(s,assert(A.intent(task,v))))
A.result(a,task,v,target,true)
assert(not A.partner(a,v,'student'))
local result=assert(A.poll(a,v,{actor=target.actor,entity=target.entity,map=target.map,key='chair',transit=false,waiting=false}))
assert(A.apply(s,result))
assert(not A.partner(a,v,'student'))
assert(A.confirm(a,result,true))
assert(not A.leisure_plan(s,v.clock,allow))
assert(not A.holds_meeting(s,v.clock,{},allow,true))
assert(not A.auto_plan(s,v.clock,allow,{relax=146},'lounge'))
assert(A.partner(a,v,'student')=='chair')
assert(not A.partner(a,v,'other'))
A.reset(a); s.npc_tasks={}; s.meetings={}; task.player_station=nil
v=snap(400)
A.result(a,task,v,target,false)
assert(not A.poll(a,v,{actor=target.actor,entity=target.entity,map=target.map,key='chair',transit=false,waiting=false}))
assert(a.pending and not A.partner(a,v,'student'))
A.poll(a,snap(521),nil); assert(not a.pending)
print('PASS: autonomous task scheduling, preflight defer, durable dedup, native observation and shared outing')
