package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local P=require('lh_station_prompt')
local p=P.new()
local permission,near,vacant=0,true,true
local writes=0
local function view() return {name='chair',key='sc',map='world',actor='player',callout=5,permission=permission,near=near,vacant=vacant,option=true} end
local function write(v,n) assert(v.permission==permission); writes=writes+1; permission=n; return n end
P.tick(p,true,1,view,view,write); assert(permission==3 and p.owned and writes==1)
near=false; vacant=false
P.tick(p,true,2,view,view,write); assert(permission==3 and writes==1)
vacant=true; P.tick(p,true,3,view,view,write); assert(permission==0 and not p.owned and writes==2)
near=true; P.tick(p,true,5,view,view,write); assert(permission==3)
permission=2; P.tick(p,true,6,view,view,write); assert(permission==2 and not p.owned and p.blocked.sc)
P.tick(p,true,10,view,view,write); assert(permission==2)
print('PASS: native station permission lease, occupancy, restoration, external change')
