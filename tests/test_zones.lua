package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local Z=require('lh_zones'); local O=require('lh_observe'); local C=require('lh_core')
assert(Z.subject('Potions Classroom')=='potions')
assert(Z.subject('Potions_Classroom')=='potions')
assert(not Z.subject('Library Annex'))
assert(not Z.subject('Potions Classroom Corridor'))
assert(not Z.subject('Shared',{potions={'Shared'},charms={'Shared'}}))
assert(Z.anchor('potions',{{id='potions_classroom',available=true}}))
assert(not Z.anchor('potions',{{id='potions_classroom',available=false}}))
assert(not Z.anchor('potions',{{id='potions_classroom',available=true},{id='Potions Classroom',available=true}}))
local cfg={school={auto_regions=true,zones={},min_minutes=10}}
local o=O.new(); local out
for i=0,12 do
  local c=C.clock(1890,10,6,540+i)
  local s={clock=c,actor='student',map='m',pos={x=10,y=0,z=0},wall=10+i*2,npcs={},combat=false,asleep=false,room={name='Potions Classroom',key='room-1'}}
  for _,e in ipairs(O.sample(o,s,cfg)) do if e.kind=='presence' then out=e end end
end
assert(out and out.subject=='potions' and out.amount>=10)
O.reset(o)
for i=0,12 do
  local c=C.clock(1890,10,6,540+i)
  local s={clock=c,actor='student',map='m',pos={x=10,y=0,z=0},wall=10+i*2,npcs={},room={name='Library Annex',key='wing'}}
  assert(#O.sample(o,s,cfg)==0)
end
print('PASS: exact named room attendance, ambiguous anchor refusal, no wing-wide attendance')
