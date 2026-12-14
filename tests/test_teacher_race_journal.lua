package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local Core=require('lh_core')
local J=require('lh_journal')
local B=require('lh_broom_course')
local s=Core.new('ravenclaw')
local function apply(e)
  local encoded=assert(J.encode(e))
  local decoded=assert(J.decode(encoded))
  return Core.apply(s,decoded)
end
local day=0
while (day+3)%7~=2 do day=day+1 end
local k=day..':charms'
local spell={id='spell:'..day..':accio:1',kind='spell',day=day,minute=550,spell='accio',subject='charms'}
local class={id='classwork:'..k..':1',kind='classwork',day=day,minute=550,subject='charms',reason=spell.id,spell='accio'}
local teacher={id='supervised:'..k,kind='supervised',day=day,minute=550,subject='charms',npc='teacher',reason=class.id}
assert(not apply(teacher))
assert(apply(spell)); assert(apply(class)); assert(apply(teacher))
assert(s.supervised[k].npc=='teacher' and not apply(teacher))
local race={id='broom_race:'..day..':1',kind='broom_race',day=day,minute=600,reason='map123',activity='start',subject='a',spell='b',npc='c',amount=300,score=40}
assert(apply(race))
local key=B.key('map123','start','a','b','c')
assert(s.broom_records[key].best==40)
race.id='broom_race:'..day..':2'; race.score=35
assert(apply(race) and s.broom_records[key].best==35 and s.broom_records[key].count==2)
race.id='broom_race:'..day..':3'; race.npc='d'; race.score=20
assert(apply(race) and s.broom_records[key].best==35)
race.id='broom_race:'..day..':4'
assert(not apply(race))
print('PASS: supervised and route records validate and round-trip through LH3')
