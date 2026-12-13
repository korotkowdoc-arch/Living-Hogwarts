package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local M=require('lh_mastery')
local s={mastery={}}
local function hit(day,spell,subject)
  M.track(s,{kind='spell',day=day,spell=spell or 'accio',subject=subject or 'charms'})
end
for i=1,20 do hit(100) end
assert(s.mastery.accio.hits==5 and M.rank(s.mastery.accio)==0)
hit(101); assert(M.rank(s.mastery.accio)==1)
for day=102,103 do for i=1,5 do hit(day) end end
assert(M.rank(s.mastery.accio)==2)
for day=104,106 do for i=1,5 do hit(day) end end
assert(M.rank(s.mastery.accio)==3)
hit(100,'crucio','defence')
assert(not s.mastery.crucio)
assert(math.abs(M.bonus(s)-0.045)<0.00001)
local m=M.new()
local v={actor='pawn',profile='ravenclaw:student',rate=1,combat=true,safe=true}
local writes=0
local function write(expected,value)
  assert(expected.actor==v.actor and expected.profile==v.profile and math.abs(expected.rate-v.rate)<0.0001)
  writes=writes+1; v.rate=value; return value
end
M.tick(m,v,s,false,write); assert(writes==0)
M.tick(m,v,s,true,write); assert(writes==1 and m.owned and v.rate>1)
M.tick(m,v,s,true,write); assert(writes==1)
v.combat=false; M.tick(m,v,s,true,write); assert(writes==2 and v.rate==1 and not m.owned)
v.combat=true; M.tick(m,v,s,true,write); assert(writes==3)
v.rate=1.5; M.tick(m,v,s,true,write); assert(writes==3 and not m.owned)
v.rate=1; M.tick(m,v,s,true,write); assert(writes==3,'do not compete with another modifier')
M.reset(m); v.safe=false; M.tick(m,v,s,true,write); assert(writes==3)
v.safe=true; M.tick(m,v,s,true,write); assert(writes==4 and m.owned)
v.profile='ravenclaw:other'; v.rate=1
M.tick(m,v,s,false,write); assert(not m.owned and writes==4,'no cross-profile restoration')
assert(#M.lines(s)>=3)
print('PASS: mastery progression, daily cap, native modifier ownership, restoration and conflict guard')
