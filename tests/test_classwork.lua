package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core')
local A=require('lh_classwork')
local J=require('lh_journal')
local Store=require('lh_store')
local c=assert(C.clock(1890,10,6,550))
assert(C.active(c)[3]=='potions')
local st=Store.new('ravenclaw')
local log={}
local function apply(e)
  assert(Store.commit(st,e))
  log[#log+1]=e
end
local function craft(id,item,minute)
  return {id=id,kind='craft',day=c.day,minute=minute or c.minute,subject='potions',reason=item,amount=1}
end
local function snap(clock,room)
  return {clock=clock,travel='foot',combat=false,asleep=false,map='castle',room={name=room,key='actual-room'},pos={x=10,y=0,z=0}}
end
local cfg={auto_regions=true}
local first=craft('brew1','wiggenweld')
apply(first)
assert(not A.evidence(st.state,first,c,snap(c,'Hogwarts'),C.active(c),cfg))
assert(not A.evidence(st.state,first,c,snap(c,'Charms Classroom'),C.active(c),cfg))
local good=snap(c,'Potions Classroom')
local proof=assert(A.evidence(st.state,first,c,good,C.active(c),cfg))
apply(proof)
assert(not A.evidence(st.state,first,c,good,C.active(c),cfg))
assert(not A.grade(st.state,c,'potions'))
local second=craft('brew2','edurus')
apply(second)
local secondProof=assert(A.evidence(st.state,second,c,good,C.active(c),cfg))
local fake={id='bad',kind='classwork',day=c.day,minute=c.minute,subject='potions',reason='wrong',spell='edurus'}
assert(not Store.commit(st,fake))
apply(secondProof)
assert(not A.grade(st.state,c,'potions'),'results without attendance do not qualify')
apply({id='presence',kind='presence',day=c.day,minute=c.minute,subject='potions',amount=10})
local grade=assert(A.grade(st.state,c,'potions'))
assert(grade.score==80)
apply(grade)
assert(not A.grade(st.state,c,'potions'))
assert(st.state.class_grades[c.day..':potions']==80 and st.state.points.ravenclaw==4)
local replay=C.new('ravenclaw')
for _,e in ipairs(log) do assert(C.apply(replay,assert(J.decode(assert(J.encode(e)))))) end
assert(replay.class_grades[c.day..':potions']==80)
assert(not A.source({kind='spell',subject='defence',spell='crucio'}))
good.combat=true; assert(not A.in_room(good,'potions',cfg))
good.combat=false; good.room=nil
assert(A.in_room(good,'potions',{zones={potions={map='castle',x=0,y=0,z=0,radius=50,height=20}}}))
good.map='other'; assert(not A.in_room(good,'potions',{zones={potions={map='castle',x=0,y=0,z=0,radius=50,height=20}}}))
print('PASS: exact classroom, verified source pairing, attendance, grading, replay and guards')
