package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core')
local R=require('lh_repair_jobs')
local B=require('lh_care_jobs')
local N=require('lh_npc')
local J=require('lh_journal')
local S=require('lh_store')
local st=S.new('ravenclaw')
local function apply(e) assert(S.commit(st,assert(J.decode(assert(J.encode(e)))))) end
local function clock(m) return {day=101,minute=m} end
local rows={}
for i=1,3 do rows[i]={key='r'..i,map_key='map1',broken=true,repairable=true,repairing=false,distance=i+3} end
for i=1,3 do
  local c=clock(480+i*10); local offer=assert(R.choose_next(st.state,c,rows)); apply(offer)
  local t=assert(R.current(st.state,c)); assert(t.target=='r'..i)
  local e={id='repair:101:r'..i,kind='repair',day=101,minute=c.minute+1,reason=t.target,spell='reparo',subject='charms'}
  apply(e); local done=assert(R.complete(st.state,e)); apply(done)
  assert(st.state.wages[done.id].amount==25)
end
assert(not R.choose_next(st.state,clock(520),rows))
local animals={{uid='42',species='puffskein',sanctuary=true,distance=4},{uid='43',species='kneazle',sanctuary=true,distance=10}}
apply(assert(B.choose(st.state,clock(530),animals)))
local function care(uid,spell,reason,m)
  apply({id='beast:101:'..uid..':'..reason,kind='beast_care',day=101,minute=m,npc=uid,spell=spell,reason=reason,subject='beasts'})
end
care('43','kneazle','feed',531)
care('42','puffskein','brush',532)
assert(not B.done(st.state,clock(532)))
care('42','puffskein','feed',533)
local done=assert(B.done(st.state,clock(533))); apply(done)
assert(st.state.wages[done.id].amount==30 and not B.done(st.state,clock(534)))
apply({id='intro',kind='interaction',day=101,minute=540,npc='poppy'})
apply(assert(N.plan(st.state,clock(540),'poppy','study',false)))
apply(assert(N.cancel(st.state,clock(541),'poppy')))
assert(not N.has_active_meeting(st.state,clock(560)))
assert(not N.cancel(st.state,clock(542),'poppy'))
print('PASS: three real restoration jobs, target-specific animal care, LH3 events and meeting cancellation')
