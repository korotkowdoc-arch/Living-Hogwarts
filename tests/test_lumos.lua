package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local L=require('lh_lumos')
local s={lumos_days={},lumos_total=0}
local l=L.new()
local function view(i,radius)
  return {actor='player',map='castle',tool='wand',ember='light_actor',active=true,component='light',radius=radius or 1000,wall=1800000000+i*2,clock={day=100,minute=500+i,stamp=144500+i}}
end
local e
for i=0,15 do local v=L.sample(l,s,view(i)); if v then e=v end end
assert(e and L.apply(s,e) and s.lumos_total==1)
assert(not L.apply(s,e))
assert(not L.sample(l,s,view(16)))
L.reset(l); L.sample(l,s,view(0)); assert(not L.sample(l,s,view(15)) and l.seconds==0)
s.lumos_total=7
assert(L.rank(s)==2)
local writes=0
local function write(v,r) writes=writes+1; return r end
L.effect(l,s,view(0),true,write)
assert(l.owned and l.owned.applied==1200 and writes==1)
L.effect(l,s,view(1,1200),true,write); assert(writes==1)
local off=view(2,1200); off.active=false
L.effect(l,s,off,false,write); assert(not l.owned and writes==2)
L.effect(l,s,view(3),true,write); assert(writes==3)
L.effect(l,s,nil,false,write)
L.effect(l,s,view(4,1200),true,write); assert(writes==3,'lost light identity must not stack radius')
l=L.new()
L.effect(l,s,view(0),true,write)
L.effect(l,s,view(1,1100),false,write); assert(not l.owned and writes==4,'do not overwrite other radius changes')
print('PASS: real Lumos duration, daily evidence, local radius lease, restoration and conflict guard')
