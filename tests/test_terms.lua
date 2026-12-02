package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local T=require('lh_terms'); local C=require('lh_core')
local s=C.new('ravenclaw'); local c=C.clock(1890,10,6,550)
assert(C.apply(s,T.start(s,c))); assert(not T.start(s,c))
assert(not T.advance(s,{day=c.day+6,minute=550}))
for stage=1,3 do
  for _,sub in ipairs(T.subjects) do
    if sub=='astronomy' then
      local day=c.day+stage
      assert(C.apply(s,{id='star:'..stage,kind='astronomy',subject='astronomy',day=day,minute=550,reason='star'..stage}))
    else
      local day=c.day+stage
      local k=day..':'..sub..':practice'
      -- Legacy assignment events remain accepted; v2 has its own evidence tests.
      assert(C.apply(s,{id='a:'..k,kind='assignment',day=day,minute=550,subject=sub,reason='practice'}))
      assert(C.apply(s,{id='d:'..k,kind='assignment_done',day=day,minute=551,subject=sub,reason='practice',amount=5}))
    end
  end
  local now={day=c.day+stage*7,minute=550}
  local e=assert(T.advance(s,now))
  assert(C.apply(s,e) and s.academy.level==stage)
  assert(not C.apply(s,e))
end
assert(s.academy.completed and not T.advance(s,{day=c.day+100,minute=550}))
print('PASS: academic stages, minimum elapsed days, required real domain outcomes and completion')
