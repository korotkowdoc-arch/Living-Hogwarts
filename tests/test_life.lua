package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local L=require('lh_life'); local C=require('lh_core'); local S=require('lh_store')
local l=L.new(); local st=S.new('gryffindor')
local function clk(m) return assert(C.clock(1890,10,6,m)) end
local function snap(i,opts)
  opts=opts or {}; local x=i*160
  return {clock=clk(550+i),wall=1760000000+2*i,actor='player',map='Map',pos={x=opts.still and 0 or x,y=0,z=0},
    combat=opts.combat==true,asleep=opts.sleep==true,onfoot=opts.onfoot~=false,
    companion=not opts.sleep and {id=opts.id or 'poppy',pos={x=(opts.still and 0 or x)+100,y=0,z=0}} or nil}
end
local function run(opts)
  L.reset(l); local out={}
  for i=0,12 do
    local s=snap(i,opts)
    if opts.sleep then s.pos.x=0 end
    for _,e in ipairs(L.sample(l,s)) do out[#out+1]=e end
  end
  return out
end
local walk=run({})
assert(#walk==1 and walk[1].kind=='social' and walk[1].activity=='walk')
assert(S.commit(st,walk[1])); assert(st.state.relationships.poppy.trust==2)
assert(not S.commit(st,walk[1]))
assert(#run({still=true})==0); assert(#run({combat=true})==0); assert(#run({onfoot=false})==0)
L.reset(l)
for i=0,12 do for _,e in ipairs(L.sample(l,snap(i,{id=i%2==0 and 'poppy' or 'sebastian'}))) do error('changing companions credited') end end
local rest=run({sleep=true}); assert(#rest==1 and rest[1].kind=='routine')
assert(S.commit(st,rest[1])); assert(st.state.routine[clk(550).day..':rest']==10)
assert(not S.commit(st,rest[1]))
L.reset(l); assert(not L.choice(l,clk(563),'poppy','chat',1,2))
L.interaction(l,'poppy',clk(563))
assert(not L.choice(l,clk(563),'sebastian','chat',1,2))
assert(not L.choice(l,clk(569),'poppy','chat',1,2))
assert(not L.choice(l,clk(563),'poppy','chat',4,2))
local choice=assert(L.choice(l,clk(563),'poppy','chat',1,2))
assert(S.commit(st,choice)); assert(st.state.relationships.poppy.trust==2)
assert(st.state.relationships.poppy.memory[2].activity=='dialogue')
assert(not S.commit(st,choice))
local J=require('lh_journal'); local replay=assert(J.decode(assert(J.encode(choice))))
assert(replay.npc=='poppy' and replay.score==1 and replay.amount==2)
L.reset(l); L.sample(l,snap(0)); local jump=snap(20); assert(#L.sample(l,jump)==0)
assert(L.period(clk(780))=='Обеденный перерыв')
print('PASS: observed companion movement, rest, dialogue choice evidence, duplicates, interruption and journal encoding')
