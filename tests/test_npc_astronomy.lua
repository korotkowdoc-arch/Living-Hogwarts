package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local N=require('lh_npc'); local A=require('lh_astronomy'); local C=require('lh_core')
local s=C.new('ravenclaw'); local c=C.clock(1890,10,6,550)
assert(C.apply(s,{id='i',kind='interaction',day=c.day,minute=c.minute,npc='poppy'}))
assert(C.apply(s,assert(N.plan(s,c,'poppy'))))
assert(not N.plan(s,c,'poppy'))
local function choice(id,m)
  return {id=id,kind='dialogue',day=c.day,minute=m,npc='poppy',reason='chat',score=m==552 and 0 or 1,amount=2}
end
assert(C.apply(s,choice('early',552))); assert(#N.completions(s,c)==0)
assert(C.apply(s,choice('later',570)))
local later=C.clock(1890,10,6,570)
local e=N.completions(s,later)[1]; assert(e and C.apply(s,e)); assert(s.meetings[c.day..':poppy'].status=='done')
assert(s.relationships.poppy.trust==0)
local s2=C.new('ravenclaw')
assert(C.apply(s2,{id='i2',kind='interaction',day=c.day,minute=c.minute,npc='poppy'}))
assert(C.apply(s2,assert(N.plan(s2,c,'poppy'))))
assert(C.apply(s2,{id='walk',kind='social',activity='walk',day=c.day,minute=570,npc='poppy'}))
local delayed=N.completions(s2,C.clock(1890,10,6,640))[1]
assert(delayed and delayed.reason=='walk' and delayed.minute==625 and C.apply(s2,delayed))
assert(#N.completions(s2,later)==0)
local n=N.new(); local snap={map='m',clock=c,wall=100}
N.update(n,snap,{{id='poppy',map='m',distance=20},{id='poppy',map='m',distance=30}})
assert(next(n.list)==nil)
N.update(n,snap,{{id='poppy',map='m',distance=20,transit=true}})
assert(N.status(n.list.poppy)=='в пути'); assert(N.fresh(n,snap))
snap.wall=116; assert(not N.fresh(n,snap))
local a=A.new(); local v={actor='telescope',player='player',map='m'}
A.setup(a,v,c,'orion'); assert(not A.finish(a,v,c,false))
local result=assert(A.finish(a,v,c,true)); assert(C.apply(s,result) and s.xp.astronomy==5)
assert(not C.apply(s,result)); A.setup(a,v,c,'other')
assert(not A.finish(a,{actor='wrong',player='player',map='m'},c,true))
print('PASS: live NPC directory, personal meeting evidence, astronomy pairing and dedupe')
