package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core'); local M=require('lh_magic')
local s=C.new('ravenclaw'); local c=C.clock(1890,10,7,550)
local function spell(id,sub,name,minute)
  return {id=id,kind='spell',day=c.day,minute=minute,subject=sub,spell=name}
end
assert(C.apply(s,spell('before','charms','accio',500)))
assert(C.apply(s,M.assignment(c,C.active(c))))
assert(C.apply(s,spell('after1','charms','depulso',551)))
assert(not M.completion(s,c,'charms'))
assert(not C.apply(s,{id='bad-finish',kind='assignment_done_v2',day=c.day,minute=551,subject='charms',reason='practice',amount=5}))
assert(C.apply(s,spell('after2','charms','accio',552)))
local done=assert(M.completion(s,c,'charms')); assert(done.kind=='assignment_done_v2' and C.apply(s,done))
local d=C.clock(1890,10,6,670); local x=C.new('gryffindor')
assert(C.apply(x,M.assignment(d,C.active(d))))
for i,name in ipairs({'crucio','imperio'}) do
  assert(C.apply(x,{id='curse'..i,kind='spell',day=d.day,minute=d.minute,subject='defence',spell=name}))
end
assert(not M.completion(x,d,'defence'))
print('PASS: non-retroactive practicals, verified completion and curriculum exclusion of unforgivable curses')
