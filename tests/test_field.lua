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
