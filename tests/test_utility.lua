package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local U=require('lh_utility')
local s={utility={revelio={},disillusionment={}}}
local u=U.new(); local scale=1
local function v(day,wall,r,active)
  return {actor='student',map='world',tool='revelio',clock={day=day,stamp=day*1440+480,minute=480},wall=1800000000+wall,outer=r,started=active,stopped=not active,safe=true,scale=scale}
end
local function write(x,n) assert(math.abs(x.scale-scale)<0.0001); scale=n; return n end
for day=100,101 do
  for i=1,3 do
    assert(U.begin(u,s,v(day,i*5,0,false),true,write))
    assert(not U.pulse(u,s,v(day,i*5+1,0,true),false))
    local e=assert(U.pulse(u,s,v(day,i*5+2,500,true),true)); assert(U.apply(s,e)); assert(not U.apply(s,e))
  end
end
assert(U.rank(s,'revelio')==1)
assert(U.begin(u,s,v(102,1,0,false),true,write) and scale==1.1 and u.owned)
assert(not U.pulse(u,s,v(102,2,500,false),true))
assert(U.release(u,v(102,2,0,false),write) and scale==1)
assert(U.begin(u,s,v(102,3,0,false),true,write)); scale=1.2
assert(not U.release(u,v(102,4,0,false),write) and scale==1.2)
U.reset(u)
local function sneak(day,wall,x,cloak)
  return {actor='student',map='world',clock={day=day,stamp=day*1440+480,minute=480},wall=1800000000+wall,pos={x=x,y=0,z=0},safe=true,disillusioned=true,cloak=cloak}
end
for i=0,10 do assert(not U.sneak(u,s,sneak(100,i*2,i*300,true))) end
local e
for i=0,10 do e=U.sneak(u,s,sneak(100,i*2,i*300,false)) or e end
assert(e and e.amount==30 and U.apply(s,e))
assert(not U.sneak(u,s,sneak(100,22,3300,false)))
U.reset(u)
assert(not U.sneak(u,s,sneak(101,1,0,false)))
assert(not U.sneak(u,s,sneak(101,2,50000,false)))
print('PASS: real pulse and stealth evidence, rank, one-shot radius lease, cloak and teleport rejection')
