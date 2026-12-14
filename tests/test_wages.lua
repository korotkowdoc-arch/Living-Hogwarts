package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local P=require('lh_wages')
local s={wages={},wage_daily={}}
local c={day=100,minute=500}
P.track(s,{id='contract_done:100:potions',kind='contract_done',day=100,minute=480,subject='potions'})
P.track(s,{id='project_done:explorer:94',kind='project_done',day=100,minute=481,subject='explorer'})
P.track(s,{id='contract_done:100:beasts',kind='contract_done',day=100,minute=482,subject='beasts'})
local balance=100
local writes=0
local function persist(e) return P.apply(s,e) end
local function dispatch(v,amount)
  assert(v.count==balance); writes=writes+1; balance=balance+amount; return balance
end
local function now() return c end
assert(not P.claim(s,c,{count=balance},persist,dispatch,now,function() return false end))
assert(writes==0 and s.wages['contract_done:100:potions'].status=='earned')
assert(not P.claim(s,c,{count=balance},function() return false end,dispatch,now))
assert(writes==0)
assert(P.claim(s,c,{count=balance},persist,dispatch,now))
assert(balance==130 and writes==1 and s.wages['contract_done:100:potions'].status=='paid')
assert(not P.claim(s,c,{count=balance},persist,function() writes=writes+1; return nil end,now))
assert(writes==2 and s.wages['project_done:explorer:94'].status=='reserved')
assert(not P.next(s,c,balance),'daily cap must include ambiguous payouts')
c.day=101
assert(P.claim(s,c,{count=balance},persist,dispatch,now))
assert(balance==165 and writes==3)
assert(not P.next(s,c,balance),'never repeat reserved payout')
assert(not P.apply(s,{id='wage_intent:contract_done:100:potions',kind='wage_intent',day=101,minute=500,reason='contract_done:100:potions',amount=30,score=balance}))
P.track(s,{id='contract_done:100:trade',kind='contract_done',day=100,minute=499,subject='trade'})
c.day=107
assert(not P.next(s,c,balance),'old entitlements expire')
print('PASS: native wages reservation, exact readback, failure before write, ambiguity, daily cap and expiry')
