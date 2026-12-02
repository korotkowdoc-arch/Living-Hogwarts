package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local E=require('lh_economy'); local K=require('lh_contracts'); local C=require('lh_core')
local s=E.new(); local c=C.clock(1890,10,6,550); local st=C.new('gryffindor')
local function v(item,n) return {key='player|'..item,item=item,count=n} end
E.before(s,'sale',v('coat',2),c,1,'vendor')
assert(not E.after(s,'sale',v('coat',2),c,1,'vendor',100))
E.before(s,'sale',v('coat',2),c,1,'vendor')
local e=assert(E.after(s,'sale',v('coat',1),c,1,'vendor',100))
assert(e.npc=='coat' and e.score==1 and e.amount==100)
local offers=K.offers(st,c,{observe_trade=true,observe_inventory=true})
assert(#offers==2); for _,x in ipairs(offers) do assert(C.apply(st,x)) end
for i,item in ipairs({'coat','hat','robe'}) do
  E.before(s,'sale',v(item,2),c,1,'vendor')
  local ev=assert(E.after(s,'sale',v(item,1),c,1,'vendor',100))
  ev.id='sale:'..i; ev.day=c.day; ev.minute=c.minute; assert(C.apply(st,ev))
end
local done=K.completions(st,c); assert(#done==1 and done[1].subject=='trade'); assert(C.apply(st,done[1])); assert(st.career.trade==11)
assert(not C.apply(st,done[1])); assert(st.sold_items.coat==1 and st.trade.vendor==300)
E.before(s,'purchase',v('seed',0),c,3,'purchase')
local purchase=assert(E.after(s,'purchase',v('seed',2),c,3,'purchase'))
purchase.id='purchase:1'; purchase.day=c.day; purchase.minute=c.minute; assert(C.apply(st,purchase)); assert(st.purchases.seed==2)
E.before(s,'forage',v('plant',0),c,2,'forage'); E.before(s,'forage',v('plant',0),c,1,'forage')
assert(E.after(s,'forage',v('plant',1),c,1,'forage'))
assert(not E.after(s,'forage',v('plant',2),c,2,'forage'))
assert(#K.completions(st,c)==0)
print('PASS: observed inventory deltas, nested transaction exclusion, distinct-item commission and reward')
