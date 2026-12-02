package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core'); local B=require('lh_bonds'); local D=require('lh_dialogue')
local s=C.new('ravenclaw')
local function choice(id,day,n,conversation,index,total)
  return {id=id,kind='dialogue',day=day,minute=600,npc=n,reason=conversation,score=index,amount=total}
end
local e=choice('first',100,'poppy','authored',1,3)
local cfg={dialogue_effects={poppy={authored={total=3,choices={[1]='kindness',[2]='interest',[3]='withdraw'}}}}}}
assert(not B.event(cfg,s,e))
assert(C.apply(s,e)); local effect=assert(B.event(cfg,s,e)); assert(C.apply(s,effect))
assert(s.relationships.poppy.trust==2)
assert(not C.apply(s,effect))
assert(not C.apply(s,{id='bad',kind='dialogue_effect',npc='other',reason=e.id,day=100,minute=600,activity='kindness'}))
for day=101,105 do
  for _,a in ipairs({'walk','study','adventure'}) do
    assert(C.apply(s,{id='social:'..day..':'..a,kind='social',day=day,minute=600,npc='poppy',activity=a}))
  end
end
assert(B.ready(s.relationships.poppy))
e=choice('interest_choice',106,'poppy','authored',2,3)
assert(C.apply(s,e)); assert(C.apply(s,assert(B.event(cfg,s,e))))
assert(s.relationships.poppy.interest==true)
local variants={{id='base',path='/Game/Base'},{id='route',path='/Game/Route',interest=true,close_bond=true,priority=1}}
assert(D.select(variants,s,{day=106,minute=600},'poppy').id=='route')
e=choice('withdraw_choice',107,'poppy','authored',3,3)
assert(C.apply(s,e)); assert(C.apply(s,assert(B.event(cfg,s,e))))
assert(not s.relationships.poppy.interest)
assert(D.select(variants,s,{day=107,minute=600},'poppy').id=='base')
print('PASS: authored choice consequences and player interest')
