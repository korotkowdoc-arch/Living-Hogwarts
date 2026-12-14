package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core'); local O=require('lh_observe'); local S=require('lh_store')
local function clk(m) return assert(C.clock(1890,10,6,m)) end
local cfg={school={min_minutes=10,zones={potions={map='Map',x=0,y=0,z=0,radius=500,height=150}}},exploration=true}
local o=O.new(); local st=S.new('gryffindor')
local function sample(m,x,z,wall,map)
  return O.sample(o,{clock=clk(m),actor='player',map=map or 'Map',pos={x=x,y=0,z=z},wall=1760000000+wall,npcs={poppy={x=x+100,y=0,z=z}}},cfg)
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
assert(not S.open(path,'ravenclaw',clk(560).stamp,'other character'))
os.remove(path)
local Magic=require('lh_magic')
assert(Magic.resolve('Accio').subject=='charms'); assert(Magic.resolve('Avada Kedavra').spell=='avada_kedavra')
assert(not Magic.resolve('NotARealSpell'))
local day=assert(C.clock(1890,10,7,550)); local m=S.new('slytherin')
assert(S.commit(m,Magic.assignment(day,C.active(day))))
for _,name in ipairs({'Accio','Depulso'}) do
  local spell=Magic.resolve(name)
  assert(S.commit(m,{id='success:'..spell.spell,kind='spell',day=day.day,minute=day.minute,spell=spell.spell,subject=spell.subject}))
end
assert(S.commit(m,assert(Magic.completion(m.state,day,'charms'))))
assert(m.state.xp.charms==7 and m.state.points.slytherin==3)
assert(not Magic.completion(m.state,day,'charms'))
assert(S.commit(m,{id='npc:1',kind='interaction',day=day.day,minute=day.minute,npc='sebastian'}))
assert(m.state.relationships.sebastian.trust==0 and #m.state.relationships.sebastian.memory==1)
print('PASS: position evidence, vertical bounds, time skips, encounter vs friendship, profile isolation, replay and rewind')
