package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local M=require('lh_meals'); local S=require('lh_shared'); local C=require('lh_core')
local m=M.new(); local c={day=100,minute=480,stamp=144480}
local a={id='ctx',length=4,ratio=0}
M.start(m,'small',a,c,10); assert(not M.finish(m,'small',a,c,14))
M.start(m,'small',a,c,10); M.interrupt(m,'small',a); a.ratio=1; assert(not M.finish(m,'small',a,c,14))
M.start(m,'small',a,c,10); local e=assert(M.finish(m,'small',a,c,14)); e.activity=M.period(c); e.id='meal:1'
local state=C.new('gryffindor'); assert(C.apply(state,e)); assert(state.meals==1); e.id='meal:2'; assert(not C.apply(state,e))
local s=S.new()
local function snap(i,npc)
  return {clock={day=100,minute=480+i,stamp=144480+i},wall=10+i*2,actor='p',map='m',pos={x=0,y=0,z=0},combat=false,asleep=false,onfoot=true,companion={id=npc or 'poppy',pos={x=100,y=0,z=0}}}
end
for i=0,5 do S.sample(s,snap(i)) end
local last=snap(5)
assert(not S.result(s,last.clock,'charms','accio',last.wall))
assert(not S.result(s,last.clock,'charms','accio',last.wall))
local shared=assert(S.result(s,last.clock,'charms','depulso',last.wall))
assert(shared.activity=='study' and C.apply(state,shared)); assert(state.relationships.poppy.trust==2)
S.sample(s,snap(6,'sebastian')); assert(not S.result(s,snap(6).clock,'charms','accio',22))
print('PASS: full meal animation, interruption, meal period cap, sustained companion and distinct practical results')
