package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local N=require('lh_npc')
local C=require('lh_core')
local Store=require('lh_store')
local J=require('lh_journal')
local day=101
local function clock(m) return {day=day,minute=m,stamp=day*1440+m} end
local function social(id,activity,m,npc)
  return {id=id,kind='social',activity=activity,day=day,minute=m,npc=npc or 'poppy'}
end
local s=C.new('ravenclaw')
assert(C.apply(s,{id='intro',kind='interaction',day=day,minute=480,npc='poppy'}))
local plan=assert(N.plan(s,clock(480),'poppy','outing'))
assert(plan.score==495 and plan.amount==675)
assert(not N.plan(s,clock(1300),'poppy','outing'))
assert(C.apply(s,plan))
assert(N.station_partner(s,clock(490),'library')==nil)
assert(N.station_partner(s,clock(500),'library')=='poppy')
assert(C.apply(s,social('early','walk',490)))
assert(#N.completions(s,clock(490))==0)
assert(C.apply(s,social('wrong_person','walk',500,'ominis')))
assert(#N.completions(s,clock(500))==0)
local meal={id='meal',kind='station_meeting',activity='meal',npc='poppy',day=day,minute=505}
assert(C.apply(s,meal))
local t=s.meetings['101:poppy']
assert(t.stages.activity=='meal' and not t.stages.travel and not t.evidence)
assert(not N.station_partner(s,clock(510),'library'))
assert(not C.apply(s,{id='fake',kind='meet_done',day=day,minute=510,npc='poppy',reason='meal'}))
assert(C.apply(s,social('study','study',520)))
assert(#N.completions(s,clock(520))==0,'second activity is not a travel stage')
assert(C.apply(s,social('travel','adventure',530)))
local done=assert(N.completions(s,clock(530))[1])
assert(done.reason=='travel')
assert(C.apply(s,done))
assert(t.status=='done')
assert(#N.completions(s,clock(540))==0)
-- The same event stream reconstructs both stages from ordinary LH3 records.
local st=Store.new('ravenclaw')
local intro={id='i',kind='interaction',day=day,minute=480,npc='poppy'}
assert(Store.commit(st,intro))
local p=assert(N.plan(st.state,clock(480),'poppy','outing'))
local walk=social('w','walk',500)
local relax={id='r',kind='station_meeting',activity='relax',npc='poppy',day=day,minute=510}
assert(Store.commit(st,p))
assert(Store.commit(st,walk))
assert(#N.completions(st.state,clock(500))==0)
assert(Store.commit(st,relax))
local finish=assert(N.completions(st.state,clock(510))[1])
assert(Store.commit(st,finish))
local replay=C.new('ravenclaw')
for _,e in ipairs({intro,p,walk,relax,finish}) do assert(C.apply(replay,assert(J.decode(assert(J.encode(e)))))) end
assert(replay.meetings['101:poppy'].status=='done')
assert(replay.meetings['101:poppy'].stages.travel=='w')
assert(replay.meetings['101:poppy'].stages.activity=='r')
-- A partial outing cannot be completed by late evidence or on another day.
local expired=C.new('ravenclaw')
assert(C.apply(expired,intro))
assert(C.apply(expired,assert(N.plan(expired,clock(480),'poppy','outing'))))
assert(C.apply(expired,walk))
assert(C.apply(expired,social('late','relax',676)))
assert(#N.completions(expired,clock(676))==0)
print('PASS: multi-stage social outing, station integration, legacy journal replay and expiry')
