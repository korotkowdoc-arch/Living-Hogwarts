package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local B=require('lh_broom_course')
local b=B.new()
local function view(i,x)
  return {actor='player',map='outdoors',travel='broom',flight={actor='broom',force_landing=false},clock={day=100,minute=480+i,stamp=144480+i},wall=1800000000+i*2,pos={x=x,y=0,z=0},yaw=0}
end
local targets={}
for i=1,3 do targets[i]={id='target'..i,map='outdoors',available=true,pos={x=i*10000,y=0,z=0}} end
assert(not B.start(b,view(0,0),{targets[1],targets[1],targets[2]}))
assert(B.start(b,view(0,0),targets))
assert(B.hint(b,view(0,0)))
local e
for i=1,12 do
  local x=i*2500
  local v=view(i,x)
  local live=B.current(b)
  local result=B.sample(b,v,live,1)
  if result then e=result; break end
end
assert(e and e.kind=='broom_course' and e.amount>=200 and e.score>=10 and not b.run)
assert(B.start(b,view(0,0),targets))
local result,msg=B.sample(b,view(1,30000),targets[1],2)
assert(not result and msg and not b.run)
assert(B.start(b,view(0,0),targets))
B.sample(b,view(1,2500),nil,3); B.sample(b,view(2,5000),nil,3)
result,msg=B.sample(b,view(3,7500),nil,3)
assert(not result and msg and not b.run)
print('PASS: real landmark route, continuous flight, duplicate targets, native arrival and jump rejection')
