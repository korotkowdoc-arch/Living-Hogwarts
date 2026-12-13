package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local A=require('lh_meeting_companion')
local a=A.new()
local c={day=100,minute=500}
local t={day=100,start=490,finish=550,status='planned',activity='outing',npc='poppy'}
local state={meetings={['100:poppy']=t}}
local row={id='poppy',distance=2,combat=false,sleeping=false,interacting=false,transit=false,waiting=false}
local allow={poppy=true}
local companion={}
assert(not A.step(a,state,c,companion,{row},allow,100,false))
assert(not A.step(a,state,c,companion,{row},{},100,true))
row.transit=true; assert(not A.step(a,state,c,companion,{row},allow,100,true)); row.transit=false
assert(not A.step(a,state,c,companion,{row,row},allow,100,true))
local req=assert(A.step(a,state,c,companion,{row},allow,100,true))
assert(req.action=='join' and req.npc=='poppy')
A.result(a,req,true,100)
companion.pending={id='poppy'}
assert(not A.step(a,state,c,companion,{row},allow,101,true))
companion.pending=nil; companion.owned={id='poppy'}
assert(not A.step(a,state,c,companion,{row},allow,102,true))
t.status='done'
state.field_trip={status='active',day=100,npc='poppy'}
assert(not A.step(a,state,c,companion,{row},allow,103,true))
state.field_trip.status='done'
local leave=assert(A.step(a,state,c,companion,{row},allow,104,true))
assert(leave.action=='leave')
A.result(a,leave,false,104)
assert(not A.step(a,state,c,companion,{row},allow,133,true))
leave=assert(A.step(a,state,c,companion,{row},allow,134,true))
A.result(a,leave,true,134)
companion.pending={id='poppy'}
assert(not A.step(a,state,c,companion,{row},allow,180,true))
companion.pending=nil; companion.owned=nil
assert(not A.step(a,state,c,companion,{row},allow,181,true))
t.status='planned'
assert(not A.step(a,state,c,companion,{row},allow,182,true),'no second join request for same plan')
A.reset(a); companion.owned={id='other'}
assert(not A.step(a,state,c,companion,{row},allow,183,true),'do not replace manually owned companions')
companion.owned=nil; req=assert(A.step(a,state,c,companion,{row},allow,184,true)); A.result(a,req,true,184)
companion.owned={id='poppy'}; A.manual(a); t.status='done'
assert(not A.step(a,state,c,companion,{row},allow,185,true),'manual control suppresses automatic dismissal')
print('PASS: physical meeting, allowlist, native companion request lifecycle and expedition preservation')
