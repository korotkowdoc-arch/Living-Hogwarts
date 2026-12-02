package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local F=require('lh_field'); local C=require('lh_core')
local state=C.new('ravenclaw'); local f=F.new()
local function snap(i,x,npc)
  return {clock={day=100,minute=480+i,stamp=144480+i},wall=10+i*2,actor='student',map='m',pos={x=x,y=0,z=0},travel='foot',onfoot=true,combat=false,asleep=false,companion=npc and {id=npc,pos={x=x+100,y=0,z=0}} or nil}
end
local t1={id='near',map='m',pos={x=5000,y=0,z=0},available=true}
local t2={id='locked',map='m',pos={x=4500,y=0,z=0},available=false}
local s=snap(0,0,'poppy')
local e,_,target=F.offer(state,s.clock,s,{t2,t1},1)
assert(e and target.id=='near' and e.npc=='poppy')
assert(C.apply(state,e))
local t=F.active(state,s.clock); assert(t and not F.offer(state,s.clock,s,{t1},2))
local out
for i=0,15 do local x=math.min(5000,i*500); local a=snap(i,x,'poppy'); local v=F.sample(f,t,a,t1,true); if v then out=v; break end end
assert(out and C.apply(state,out)); assert(state.relationships.poppy.trust==4 and state.career.explorer==3 and state.points.ravenclaw==2)
assert(not C.apply(state,out)); assert(not F.active(state,s.clock)); assert(not F.offer(state,s.clock,s,{t1},3))
local state2=C.new('gryffindor')
assert(C.apply(state2,e)); t=F.active(state2,s.clock); F.reset(f)
F.sample(f,t,s,t1,true)
for i=1,10 do assert(not F.sample(f,t,snap(i,5000,'poppy'),t1,true)) end -- teleport alone never counts
F.reset(f); for i=0,15 do assert(not F.sample(f,t,snap(i,math.min(5000,i*500),'other'),t1,true)) end
assert(C.apply(state2,F.cancel(t,s.clock,4))); assert(not F.active(state2,s.clock))
assert(C.apply(state2,assert(F.offer(state2,s.clock,s,{t1},5))))
print('PASS: real available landmark selection, continuous walking, companion continuity, cancellation, daily completion')

-- Graduates can continue with new real destinations, but not farm the same landmark.
state.academy.completed=true
local t3={id='far',map='m',pos={x=10000,y=0,z=0},available=true}
local start=snap(16,5000,'poppy')
local next_e,_,next_target=F.offer(state,start.clock,start,{t1,t3},6)
assert(next_e and next_target.id=='far' and C.apply(state,next_e))
local trip=F.active(state,start.clock); assert(trip.ordinal==2)
F.reset(f); local second
for i=16,32 do local v=F.sample(f,trip,snap(i,math.min(10000,5000+(i-16)*500),'poppy'),t3,true); if v then second=v; break end end
assert(second and second.id~=out.id and C.apply(state,second))
assert(state.field_counts[100]==2 and state.career.explorer==6 and state.points.ravenclaw==2)
assert(not F.offer(state,start.clock,start,{t1,t3},7))
assert(not C.apply(state, {id='revisit',kind='field_offer',day=100,minute=520,reason='near',spell=F.map_id('m'),activity='solo',amount=50}))
