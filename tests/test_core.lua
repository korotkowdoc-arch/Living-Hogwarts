package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core'); local J=require('lh_journal')
local s=C.new('ravenclaw')
local monday=assert(C.clock(1890,10,6,550)); assert(monday.weekday==1)
assert(C.clock(1900,2,29,0)==nil); assert(C.clock(2000,2,29,0))
assert(C.active(monday)[3]=='potions'); assert(C.tick(s,monday)); assert(not C.tick(s,monday))
local e={id='lesson:1',kind='lesson',day=monday.day,minute=550,subject='potions',score=80}
assert(C.apply(s,e)); assert(s.points.ravenclaw==4); assert(s.xp.potions==9)
assert(not C.apply(s,e)); e.id='lesson:2'; assert(not C.apply(s,e)); e.id='lesson:1'
assert(not C.apply(s,{id='bad',kind='lesson',day=monday.day,minute=650,subject='potions',score=80}))
for i=1,21 do local ok=C.apply(s,{id='spell:'..i,kind='spell',day=monday.day,spell='accio',subject='charms'}); assert(ok==(i<=20)) end
assert(s.xp.charms==20); assert(C.level(s,'charms')==3)
for i=1,3 do assert(C.apply(s,{id='social:'..i,kind='social',day=monday.day+i,npc='poppy',activity='help'})) end
assert(s.relationships.poppy.trust==15); assert(s.letters.poppy.kind=='invitation')
assert(not C.apply(s,{id='social:repeat',kind='social',day=monday.day+3,npc='poppy',activity='help'}))
local path=os.tmpname(); assert(J.append(path,e)); local r=C.new('ravenclaw'); assert(J.replay(path,r,C.apply)==1); assert(r.xp.potions==9)
local f=assert(io.open(path,'ab')); f:write('bad\n'); f:close(); assert(not J.replay(path,C.new('ravenclaw'),C.apply)); os.remove(path)
assert(not J.encode({id='bad\nline'})); assert(not J.decode('x'))
print('PASS: calendar, schedule, attendance, points, XP, social memory, invitation, event dedupe, journal replay/corruption')
