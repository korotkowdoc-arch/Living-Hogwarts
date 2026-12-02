package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local L=require('lh_station_life'); local C=require('lh_core')
local l=L.new(); local state=C.new('ravenclaw')
local function snap(i,key,partner,partner_key)
  return {clock={day=100,minute=480+i,stamp=144480+i},wall=10+i*2,actor='student',map='m',travel='foot',asleep=false,combat=false,pos={x=10,y=0,z=0},station=key and {key=key,kind='library',partner=partner,partner_key=partner and (partner_key or 'other_chair')}}
end
for i=0,12 do for _,e in ipairs(L.sample(l,snap(i,'table','poppy'))) do C.apply(state,e) end end
assert(state.station_days['100:library'] and state.relationships.poppy.trust==2)
L.reset(l); local other=C.new('gryffindor')
for i=0,20 do for _,e in ipairs(L.sample(l,snap(i,'table',i%2==0 and 'poppy' or 'sebastian'))) do C.apply(other,e) end end
assert(next(other.relationships)==nil)
L.reset(l); for i=0,20 do assert(#L.sample(l,snap(i,nil,'poppy'))==0) end
L.reset(l); local moved=C.new('gryffindor')
for i=0,20 do for _,e in ipairs(L.sample(l,snap(i,'table','poppy','chair'..i%2))) do C.apply(moved,e) end end
assert(next(moved.relationships)==nil)
print('PASS: actual station continuity and same-partner shared activity')

local N=require('lh_npc')
local natural=C.new('ravenclaw')
assert(C.apply(natural,{id='intro',kind='interaction',day=100,minute=460,npc='poppy'}))
assert(C.apply(natural,assert(N.plan(natural,{day=100,minute=460},'poppy','study'))))
assert(N.station_partner(natural,{day=100,minute=480},'library')=='poppy')
assert(not N.station_partner(natural,{day=100,minute=480},'dining'))
L.reset(l)
for i=0,12 do
  local v=snap(i,'table','poppy'); v.station.planned=true
  for _,e in ipairs(L.sample(l,v)) do C.apply(natural,e) end
end
assert(natural.relationships.poppy.trust==0)
assert(#N.completions(natural,{day=100,minute=492})==1)
assert(C.apply(natural,N.completions(natural,{day=100,minute=492})[1]))
assert(natural.meetings['100:poppy'].status=='done')
assert(not N.station_partner(natural,{day=100,minute=493},'library'))
print('PASS: natural station meeting without follower or artificial trust')
