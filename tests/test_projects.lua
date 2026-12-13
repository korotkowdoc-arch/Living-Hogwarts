package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core')
local P=require('lh_projects')
local Store=require('lh_store')
local J=require('lh_journal')
local st=Store.new('ravenclaw')
local log={}
local function apply(e)
  assert(Store.commit(st,e))
  log[#log+1]=e
end
local cfg={observe_inventory=true,observe_crafting=true,observe_trade=true}
local function evt(kind,id,day,minute,reason,npc)
  local e={id=id,kind=kind,day=day,minute=minute,reason=reason,amount=1}
  if kind=='craft' then e.subject='potions' end
  if kind=='trade' then e.npc=npc; e.score=1; e.amount=20 end
  return e
end
apply(evt('forage','before',100,479,'preoffer'))
local offers=P.offers(st.state,{day=100,minute=480},cfg)
assert(#offers==1 and offers[1].subject=='apothecary')
apply(offers[1])
assert(#P.offers(st.state,{day=101,minute=500},cfg)==0)
assert(not st.state.projects.apothecary.progress.ingredients)
apply(evt('forage','f1',100,481,'dittany'))
apply(evt('forage','f2',100,482,'dittany'))
apply(evt('forage','f3',100,483,'lacewing'))
apply(evt('forage','f4',100,484,'leech'))
apply(evt('craft','c1',100,485,'wiggenweld'))
apply(evt('craft','c2',100,486,'edurus'))
apply(evt('trade','s1',100,487,'vendor','hat'))
apply(evt('trade','s2',100,488,'vendor','gloves'))
assert(#P.completions(st.state,{day=100,minute=489})==0,'one day not enough')
apply(evt('forage','f5',101,480,'dittany'))
local done=assert(P.completions(st.state,{day=101,minute=480})[1])
assert(done.subject=='apothecary')
assert(#P.completions(st.state,{day=107,minute=480})==0,'expired project')
apply(done)
assert(st.state.projects.apothecary.status=='done')
assert(st.state.project_completions.apothecary==1)
assert(st.state.reputation['project:apothecary']==5)
assert(not Store.commit(st,done))
assert(#P.offers(st.state,{day=106,minute=500},cfg)==0)
assert(#P.offers(st.state,{day=107,minute=500},cfg)==1)
local replay=C.new('ravenclaw')
for _,e in ipairs(log) do assert(C.apply(replay,assert(J.decode(assert(J.encode(e)))))) end
assert(replay.projects.apothecary.status=='done' and replay.project_completions.apothecary==1)
assert(#P.offers(C.new('ravenclaw'),{day=100,minute=480},{})==0)
print('PASS: cross-system projects, post-acceptance evidence, uniqueness, duration, rewards and replay')
