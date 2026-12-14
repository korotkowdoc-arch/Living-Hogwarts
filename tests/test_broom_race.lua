package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local B=require('lh_broom_course')
local b=B.new()
local function view(i,x)
  return {actor='player',map='outdoors',travel='broom',flight={actor='broom',force_landing=false},clock={day=100,minute=480+i,stamp=144480+i},wall=1800000000+i*2,pos={x=x,y=0,z=0},yaw=0}
end
local targets={}
for i=0,3 do targets[i+1]={id='target'..i,map='outdoors',available=true,pos={x=i*10000,y=0,z=0}} end
assert(not B.start_race(b,view(0,-3000),targets,{}))
assert(B.start_race(b,view(0,0),targets,{}))
assert(b.run.race.anchor=='target0')
local e
for i=1,12 do
  local v=view(i,i*2500)
  local result=B.sample(b,v,B.current(b),1)
  if result then e=result; break end
end
assert(e and e.kind=='broom_race' and e.activity=='target0' and e.subject=='target1' and e.spell=='target2' and e.npc=='target3')
local k=B.key(e.reason,e.activity,e.subject,e.spell,e.npc)
local records={[k]={map=e.reason,start=e.activity,a=e.subject,b=e.spell,c=e.npc,best=e.score}}
assert(B.start_race(b,view(0,0),targets,records))
assert(b.run.race.best==e.score)
assert(B.hint(b,view(0,0)):find(tostring(e.score),1,true))
B.reset(b)
assert(B.start_race(b,view(0,0),targets,records))
-- Cross target1 in a single sample without ending inside its radius.
B.sample(b,view(1,6000),nil,2)
local v=view(2,14000)
assert(B.arrival_candidate(b,v))
local _,msg=B.sample(b,v,targets[2],2)
assert(msg and b.run.index==2)
print('PASS: stable anchor route, route-specific record, fast checkpoint crossing')
