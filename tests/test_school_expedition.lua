package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local F=require('lh_field')
local C=require('lh_core')
local J=require('lh_journal')
local s=C.new('ravenclaw')
local f=F.new()
local log={}
local function apply(e)
  assert(C.apply(s,e))
  log[#log+1]=e
end
local function snap(i,x)
  return {clock={day=100,minute=480+i,stamp=144480+i},wall=10+i*2,actor='student',map='m',pos={x=x,y=0,z=0},travel='foot',onfoot=true,combat=false,asleep=false}
end
local targets={}
for i=1,3 do targets[i]={id='target'..i,map='m',pos={x=i*5000,y=0,z=0},available=true} end
assert(not F.offer(s,snap(0,0).clock,snap(0,0),{targets[1],targets[1]},1,true))
local time=0
local previous=nil
for leg=1,3 do
  local start=(leg-1)*5000
  local a=snap(time,start)
  local offer,msg,target
  if previous then
    local changed=snap(time,start); changed.companion={id='poppy',pos={x=start+100,y=0,z=0}}
    assert(not F.next_leg(s,a.clock,changed,targets,leg,previous),'do not silently switch participants')
    offer,msg,target=F.next_leg(s,a.clock,a,targets,leg,previous)
  else offer,msg,target=F.offer(s,a.clock,a,targets,leg,true) end
  assert(offer and offer.kind=='field_offer_chain' and target.id=='target'..leg)
  apply(offer)
  local t=assert(F.active(s,a.clock))
  assert(t.chain and t.ordinal==leg)
  assert(not F.next_leg(s,a.clock,a,targets,leg+10,t),'uncompleted leg cannot advance')
  F.reset(f)
  local event
  for i=0,20 do
    local x=math.min(leg*5000,start+i*500)
    local result=F.sample(f,t,snap(time+i,x),target,true)
    if result then event=result; time=time+i+1; break end
  end
  assert(event)
  apply(event)
  previous=t
end
assert(s.field_counts[100]==3 and s.points.ravenclaw==2 and s.career.explorer==9)
local a=snap(time,15000)
assert(not F.offer(s,a.clock,a,targets,10,true))
assert(not F.next_leg(s,a.clock,a,targets,10,previous))
assert(not C.apply(s,{id='fourth',kind='field_offer_chain',day=100,minute=a.clock.minute,reason='fourth',spell=F.map_id('m'),activity='solo',amount=100}))
local replay=C.new('ravenclaw')
for _,e in ipairs(log) do assert(C.apply(replay,assert(J.decode(assert(J.encode(e)))))) end
assert(replay.field_counts[100]==3 and replay.field_trip.status=='done')
print('PASS: three verified field legs, duplicate rejection, unique targets, day cap and legacy journal format')
