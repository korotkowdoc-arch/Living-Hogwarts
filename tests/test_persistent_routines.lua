package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local R=require('lh_routines')
local N=require('lh_npc')
local s={relationships={poppy={}},npc_routines={},routine_daily={},meetings={}}
local function observe(day,minute,reason)
  local c={day=day,minute=minute,stamp=day*1440+minute}
  local snap={clock=c,map='castle',wall=day*100+minute,travel='foot',combat=false,asleep=false}
  local row={id='poppy',map='castle',distance=10,station=reason,combat=false,sleeping=false,transit=false,waiting=false,interacting=false}
  local n=N.new(); N.update(n,snap,{row})
  local events=R.events(s,n,snap)
  assert(#events==1 and R.apply(s,events[1]))
  assert(#R.events(s,n,snap)==0)
end
observe(100,610,'bookshelf')
observe(101,620,'bookshelf')
assert(not R.recommend(s,{day=102,minute=480},'poppy','study'))
observe(102,630,'bookshelf')
local c={day=103,minute=480}
local rec=assert(R.recommend(s,c,'poppy','study'))
assert(rec.start==605 and rec.days==3)
assert(not R.recommend(s,c,'poppy','meal'))
local event=assert(N.plan(s,c,'poppy','study',true))
assert(event.kind=='meet_plan_routine' and event.score==605 and event.amount==665)
local fake={kind=event.kind,day=event.day,minute=event.minute,npc=event.npc,activity=event.activity,reason=event.reason,score=606,amount=666}
assert(not N.apply(s,fake))
assert(N.apply(s,event) and s.meetings['103:poppy'].learned==3)
assert(not R.recommend(s,{day=117,minute=480},'poppy','study'))
assert(#R.lines(s,c,{poppy='Поппи'})>=2)
local state={relationships={poppy={}},npc_routines={},routine_daily={},meetings={}}
local ordinary=assert(N.plan(state,c,'poppy','study',true))
assert(ordinary.kind=='meet_plan' and ordinary.score==495 and N.apply(state,ordinary))
print('PASS: repeated physical NPC observations, activity-specific inferred meeting window and legacy fallback')
