package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local C=require('lh_core'); local K=require('lh_contracts'); local G=require('lh_guide')
local s=C.new('ravenclaw'); local c=C.clock(1890,10,6,550)
local cfg={field_trips=true,observe_flight=true}
assert(#K.offers(s,c,cfg)==0)
assert(not C.apply(s,{id='bad_offer',kind='contract_offer',day=c.day,minute=550,subject='flight',amount=2}))
s.academy.completed=true -- fixture: programme progression is covered separately in test_terms
local offers=K.offers(s,c,cfg); assert(#offers==2)
for _,e in ipairs(offers) do assert(C.apply(s,e)) end
assert(#K.offers(s,c,cfg)==0)
local function fly(id)
  return {id=id,kind='flight',day=c.day,minute=551,reason='broom',amount=150,score=20}
end
assert(C.apply(s,fly('f1'))); assert(not C.apply(s,fly('f1')))
assert(#K.completions(s,c)==0)
assert(C.apply(s,fly('f2')))
assert(C.apply(s,{id='trip',kind='field_offer',day=c.day,minute=551,reason='anchor',spell='map',activity='solo',amount=100}))
assert(C.apply(s,{id='arrival',kind='field_done',day=c.day,minute=552,reason='anchor',spell='map',activity='solo',amount=100,score=20}))
c=C.clock(1890,10,6,553)
local done=K.completions(s,c); assert(#done==2)
for _,e in ipairs(done) do assert(C.apply(s,e)) end
assert(#K.completions(s,c)==0 and s.career.flight==9 and s.career.explorer==8)
assert(C.apply(s,{id='sale',kind='trade',day=c.day,minute=553,reason='vendor',amount=50,npc='item',score=1}))
assert(s.trade_daily[c.day]==50 and s.trade_daily_count[c.day]==1)
local found=false
for _,page in ipairs(G.pages(s,c,{name='Student'},cfg)) do
  if page.title=='Торговый журнал' then found=page.body:find('Выручка сегодня: 50',1,true)~=nil end
end
assert(found)
print('PASS: graduate work contracts, verified progress, sale ledger and guide')
