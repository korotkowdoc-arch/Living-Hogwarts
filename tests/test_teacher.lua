package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local T=require('lh_teacher')
local t=T.new()
local state={supervised={}}
local function view(i)
  return {actor='player',map='castle',teacher='teacher_actor',npc='teacher',station='station',subject='charms',clock={stamp=100*1440+540+i,day=100,minute=540+i},wall=1800000000+2*i}
end
local v=view(8)
local source={id='classwork:100:charms:1',kind='classwork',day=100,minute=548,subject='charms'}
assert(not T.evidence(t,state,source,v))
for i=0,8 do T.sample(t,view(i)) end
local e=assert(T.evidence(t,state,source,v))
assert(not T.apply(state,e,{540,600,'charms'}))
T.track(state,source)
assert(not T.apply(state,e,{540,600,'defence'}))
assert(T.apply(state,e,{540,600,'charms'}))
assert(not T.evidence(t,state,source,v))
assert(not T.apply(state,e,{540,600,'charms'}))
state.supervised={}
local wrong=view(8); wrong.station='other'
assert(not T.evidence(t,state,source,wrong))
T.sample(t,view(20))
assert(not T.evidence(t,state,source,v))
print('PASS: supervised classwork requires continuous native presence and matching source')
