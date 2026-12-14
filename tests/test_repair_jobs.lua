package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local R=require('lh_repair_jobs')
local W=require('lh_wages')
local s={repair_jobs={},repair_daily={},career={},wages={},wage_daily={}}
local c={day=100,minute=600}
local a={key='1:2',map_key='map1',broken=true,repairable=true,repairing=false,distance=10,angle=0}
local b={key='2:3',map_key='map1',broken=true,repairable=true,repairing=false,distance=5,angle=-40}
local e,t=R.choose(s,c,{a,b,b})
assert(e and t==a)
assert(R.apply(s,e))
assert(not R.choose(s,c,{a,b}))
assert(R.hint(s.repair_jobs[100],{a,b}):find('10',1,true))
assert(not R.hint(s.repair_jobs[100],{a,a}))
local wrong={id='repair:100:2:3',kind='repair',day=100,minute=601,reason=b.key}
assert(not R.complete(s,wrong))
local repair={id='repair:100:1:2',kind='repair',day=100,minute=601,reason=a.key}
local done=assert(R.complete(s,repair))
assert(not R.apply(s,done))
R.track(s,repair); assert(R.apply(s,done))
W.track(s,done)
assert(s.career.artificer==3 and s.wages[done.id].amount==25)
assert(not R.apply(s,done))
assert(not R.complete(s,repair))
print('PASS: live repair selection, target identity, source proof, direction and wage entitlement')
