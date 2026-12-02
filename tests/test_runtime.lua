package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core'); local O=require('lh_observe'); local S=require('lh_store')
local function clk(m) return assert(C.clock(1890,10,6,m)) end
local cfg={school={min_minutes=10,zones={potions={map='Map',x=0,y=0,z=0,radius=500,height=150}}},exploration=true}
local o=O.new(); local st=S.new('gryffindor')
local function sample(m,x,z,wall,map)
  return O.sample(o,{clock=clk(m),actor='player',map=map or 'Map',pos={x=x,y=0,z=z},wall=wall,npcs={poppy={x=x+100,y=0,z=z}}},cfg)
end
for i=0,12 do
  for _,e in ipairs(sample(540+i,i*20,0,i*2)) do S.commit(st,e) end
end
assert(st.state.presence[clk(540).day..':potions']>=10)
assert(st.state.points.gryffindor==2)
assert(next(st.state.encounters)); assert(not next(st.state.relationships))
assert(next(st.state.explored))
O.reset(o); sample(540,0,0,0); assert(#sample(570,0,0,2)==0)
O.reset(o); sample(540,0,300,0); for i=1,15 do for _,e in ipairs(sample(540+i,0,300,i*2)) do assert(e.kind~='presence') end end
local path=os.tmpname(); os.remove(path)
local a=assert(S.open(path,'ravenclaw',clk(540).stamp))
local e={id='lesson:1',kind='presence',day=clk(550).day,minute=550,subject='potions',amount=10}
assert(S.commit(a,e)); assert(a.state.points.ravenclaw==2)
assert(not S.commit(a,e))
local b=assert(S.open(path,'ravenclaw',clk(560).stamp)); assert(b.count==1 and b.state.points.ravenclaw==2)
assert(not S.open(path,'slytherin',clk(560).stamp)); assert(not S.open(path,'ravenclaw',clk(540).stamp))
assert(not S.commit(b,{id='older',kind='explore',day=clk(540).day,minute=540,reason='test'})); assert(b.locked)
os.remove(path)
print('PASS: position evidence, vertical bounds, time skips, encounter vs friendship, profile isolation, replay and rewind')
