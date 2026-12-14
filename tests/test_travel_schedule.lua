package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local T=require('lh_travel')
local N=require('lh_npc')
local M=require('lh_mastery')
local B=require('lh_broom_course')
local t=T.new()
local function view(i,x,mode)
  return {actor='player',map='world',travel=mode or 'foot',flight={actor='broom',force_landing=false},clock={day=100,minute=480+i,stamp=144480+i},wall=1000+i*2,pos={x=x,y=0,z=0}}
end
local function anchor(id,x) return {id=id,map='world',available=true,pos={x=x,y=0,z=0}} end
local rows={anchor('a',0),anchor('b',10000)}
assert(T.due(t,view(0,0))); assert(not T.sample(t,view(0,0),rows,1))
local e
for i=1,5 do e=T.sample(t,view(i,i*2000),i==5 and rows or nil,1) end
assert(e and e.kind=='journey' and e.subject=='a' and e.spell=='b' and e.amount==100 and e.score==10)
local s={journey_daily={},journeys={},journey_totals={foot={count=0,metres=0,seconds=0},broom={count=0,metres=0,seconds=0}}}
assert(T.apply(s,e) and s.journey_totals.foot.metres==100 and #s.journeys==1)
s.journey_daily[100]=6; assert(not T.apply(s,e))
T.reset(t); T.sample(t,view(0,0),rows,2)
assert(not T.sample(t,view(1,10000),rows,2),'teleport is not a journey')
T.reset(t); T.sample(t,view(0,0),rows,3)
assert(not T.sample(t,view(1,2000,'broom'),rows,3),'mode change resets journey')
local state={relationships={a={},b={},c={},d={}},meetings={},npc_routines={}}
local c={day=100,minute=480}
local a=assert(N.plan(state,c,'a','study',false)); assert(N.apply(state,a))
local b=assert(N.plan(state,c,'b','meal',false))
assert(b.kind=='meet_plan_window' and b.score==565 and b.amount==625)
b.score=564; assert(not N.apply(state,b)); b.score=565; assert(N.apply(state,b))
local outing=assert(N.plan(state,c,'c','outing',false)); assert(outing.score==635 and N.apply(state,outing))
assert(not N.plan(state,c,'d','study',false))
local school={relationships={a={}},meetings={},npc_routines={},academy={completed=false}}
-- Day 103 is Monday ((103+3)%7 == 1); first free 60-min window after both classes.
local lesson=assert(N.plan(school,{day=103,minute=510},'a','study',false))
assert(lesson.kind=='meet_plan_window' and lesson.score==730 and N.apply(school,lesson))
local mastery={repair_daily={['1:a']=true,['1:b']=true,['2:a']=true,['2:b']=true,['3:c']=true}}
local rank,days,total=M.repair_rank(mastery); assert(rank==1 and days==3 and total==5)
-- Closest first anchor is a dead end; the other three form a legal route.
local bstate=B.new()
local function l(id,x,y) local a=anchor(id,x); a.pos.y=y; return a end
local targets={l('dead',-10000,0),l('a',65000,0),l('b',130000,0),l('c',195000,0)}
assert(B.start(bstate,view(0,0,'broom'),targets))
assert(bstate.run.points[1].id=='a' and bstate.run.points[3].id=='c')
-- Verify the new event types survive the same journal format used by profiles.
local Core=require('lh_core')
local J=require('lh_journal')
local Store=require('lh_store')
local st=Store.new('ravenclaw')
assert(Store.commit(st,assert(J.decode(assert(J.encode(e))))))
assert(st.state.journey_totals.foot.metres==100)
local replay=Core.new('ravenclaw')
assert(Core.apply(replay,assert(J.decode(assert(J.encode(e))))))
assert(replay.journeys[1].to=='b')
local weekend=101
for _,npc in ipairs({'a','b'}) do
  assert(Store.commit(st,{id='intro:'..npc,kind='interaction',day=weekend,minute=480,npc=npc}))
  local plan=assert(N.plan(st.state,{day=weekend,minute=480},npc,'study',false))
  assert(Store.commit(st,assert(J.decode(assert(J.encode(plan))))))
end
assert(st.state.meetings['101:b'].start==565)
print('PASS: physical journeys, daily cap, teleport and mode rejection, conflict-free meetings, Reparo proficiency and route backtracking')
