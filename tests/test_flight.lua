package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local F=require('lh_flight'); local C=require('lh_core')
local function snap(i,kind)
  return {clock={day=100,minute=480+i,stamp=144480+i},wall=10+i*2,actor='student',map='m',pos={x=i*1500,y=0,z=1000},travel=kind or 'broom',flight={actor='broom',force_landing=false,boost=false,hover=false}}
end
local f=F.new(); local out
for i=0,8 do local e=F.sample(f,snap(i),1); if e then out=e end end
assert(out and out.amount==120 and out.score==16)
local s=C.new('gryffindor'); assert(C.apply(s,out) and s.flight.metres==120 and s.career.flight==2)
assert(not C.apply(s,out))
local a=snap(0,'foot'); local b=snap(1)
assert(F.same_rider_transition(a,b)); b.actor='other'; assert(not F.same_rider_transition(a,b))
F.reset(f); F.sample(f,snap(0),2); local jump=snap(1); jump.pos.x=100000; assert(not F.sample(f,jump,2)); assert(f.metres==0)
F.reset(f); F.sample(f,snap(0),3); local forced=snap(1); forced.flight.force_landing=true; assert(not F.sample(f,forced,3))
print('PASS: controlled broom segments, same-rider transitions, teleport exclusion, domain XP')
