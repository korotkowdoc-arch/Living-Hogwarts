package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local B=require('lh_broom_course')
local b=B.new()
local epoch=1800000000
local function view(mode,x,wall)
  return {travel=mode,onfoot=mode=='foot',combat=false,asleep=false,actor='student',map='world',clock={day=100,stamp=144480,minute=480},wall=epoch+wall,pos={x=x,y=0,z=0},flight={actor='broom',force_landing=false}}
end
local points={}
for i=0,3 do points[#points+1]={id='a'..i,map='world',available=true,pos={x=i*20000,y=0,z=0}} end
local function live(map,id) for _,v in ipairs(points) do if v.map==map and v.id==id then return v end end end
local entry={anchors={'a0','a1','a2','a3'}}
assert(not B.arm(b,view('foot',5000,1),entry,points))
assert(B.arm(b,view('foot',0,1),entry,points))
assert(not B.poll_ticket(b,view('foot',0,2),live,{},epoch+2) and b.ticket)
assert(B.poll_ticket(b,view('broom',0,3),live,{},epoch+3)=='started')
assert(b.run.race.anchor=='a0' and b.run.points[3].id=='a3')
B.reset(b); assert(B.arm(b,view('foot',0,1),entry,points))
assert(B.poll_ticket(b,view('broom',3000,2),live,{},epoch+2)=='expired' and not b.run)
B.reset(b); assert(not B.arm(b,view('foot',0,1),{anchors={'a0','a1','a1','a3'}},points))
assert(B.arm(b,view('foot',0,1),entry,points))
local bad=view('broom',0,2); bad.flight.force_landing=true
assert(B.poll_ticket(b,bad,live,{},epoch+2)=='expired' and not b.run)
assert(B.arm(b,view('foot',0,1),entry,points))
local fighting=view('foot',0,2); fighting.combat=true
assert(B.poll_ticket(b,fighting,live,{},epoch+2)=='expired')
print('PASS: authored race, real start, takeoff, exact route and departure guard')
