package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local M=require('lh_mount')
local T=require('lh_travel')
local F=require('lh_field')
local Flight=require('lh_flight')
local Core=require('lh_core')
local function v(i,x,mode)
  return {actor='student',map='world',clock={day=100,minute=480+i,stamp=144480+i},wall=1000+i*2,pos={x=x,y=0,z=0},travel=mode or 'mount',mount_safe=true,onfoot=mode=='foot',combat=false,asleep=false,mount={actor='creature',handler='handler',component='comp',kind='winged',movement=0}}
end
local function anchor(id,x) return {id=id,map='world',available=true,pos={x=x,y=0,z=0}} end
assert(M.kind(2)=='graphorn' and M.kind(3)=='winged' and not M.kind(6))
assert(M.mode(v(0,0))=='mount_ground')
local fly=v(0,0); fly.mount.movement=1; assert(M.mode(fly)=='mount_air')
fly.mount.kind='graphorn'; assert(not M.mode(fly))
local rows={anchor('a',0),anchor('b',10000)}
local t=T.new(); local e
for i=0,5 do local scan=(i==0 or i==5) and rows or nil; e=T.sample(t,v(i,i*2000),scan,1) end
assert(e and e.reason=='mount_ground')
local s=Core.new('ravenclaw'); assert(Core.apply(s,e) and s.journey_totals.mount_ground.metres==100)
T.reset(t); T.sample(t,v(0,0),rows,2)
local other=v(1,2000); other.mount.actor='other'; T.sample(t,other,nil,2); assert(not t.start)
assert(Flight.same_rider_transition(v(0,0,'foot'),v(1,1000)))
local unknown=v(1,1000); unknown.mount=nil; assert(not Flight.same_rider_transition(v(0,0,'foot'),unknown))
local target=anchor('end',12000)
local f=F.new()
local trip={day=100,status='active',map=F.map_id('world'),target='end',activity='solo',started='start'}
for i=0,9 do assert(not F.sample(f,trip,v(i,math.min(12000,i*2000)),target,true,false,true)) end
assert(not F.sample(f,trip,v(10,12000,'foot'),target,true,false,true))
for i=11,13 do e=F.sample(f,trip,v(i,12000,'foot'),target,true,false,true) end
assert(e and e.kind=='field_done' and e.amount>=120)
print('PASS: SDK mount classification, identity continuity, ground transport and dismount expedition')
