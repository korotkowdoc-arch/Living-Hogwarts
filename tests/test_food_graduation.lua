package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local E=require('lh_economy'); local C=require('lh_core'); local G=require('lh_guide')
local s=C.new('ravenclaw'); local c=C.clock(1890,10,6,550); local x=E.new()
local function v(n) return {key='player|food',item='food',count=n} end
E.before(x,'food_used',v(3),c,1,'food_used')
assert(not E.after(x,'food_used',v(3),c,1,'food_used'))
E.before(x,'food_used',v(3),c,1,'food_used')
local e=assert(E.after(x,'food_used',v(2),c,1,'food_used'))
e.id='food:1'; e.day=c.day; e.minute=c.minute
assert(C.apply(s,e) and s.food_used.food==1 and s.food_daily[c.day]==1 and s.meals==0)
assert(not C.apply(s,e))
assert(C.next_lesson(c,s))
s.academy.completed=true
assert(not C.active(c,s) and not C.next_lesson(c,s) and not C.tick(s,c))
local pages=G.pages(s,c,{name='Student'},{})
assert(pages[1].body:find('свободный день',1,true))
print('PASS: observed food use, no double meal count, graduate schedule')
