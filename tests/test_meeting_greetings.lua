package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local N=require('lh_npc')
local R=require('lh_greetings')
local n=N.new()
local r=R.new()
local c={day=100,minute=500,stamp=144500}
local snap={clock=c,map='m',wall=100,travel='foot',combat=false,asleep=false}
local state={meetings={['100:poppy']={npc='poppy',day=100,start=490,finish=550,status='planned'}}}
local row={id='poppy',map='m',distance=2,combat=false,sleeping=false,interacting=false,transit=false,waiting=false}
local allow={poppy=true}
N.update(n,snap,{row})
assert(N.greeting_candidate(n,state,snap,allow)=='poppy')
assert(not N.greeting_candidate(n,state,snap,{}))
row.transit=true; N.update(n,snap,{row}); assert(not N.greeting_candidate(n,state,snap,allow))
row.transit=false; N.update(n,snap,{row,row}); assert(not N.greeting_candidate(n,state,snap,allow))
N.update(n,snap,{row})
local tries=0
local function dispatch(id) assert(id=='poppy'); tries=tries+1; return tries==2 end
assert(not R.auto(r,c,'poppy',allow,100,dispatch))
assert(not R.auto(r,c,'poppy',allow,129,dispatch) and tries==1)
assert(R.auto(r,c,'poppy',allow,130,dispatch) and tries==2)
assert(not R.auto(r,c,'poppy',allow,200,dispatch) and tries==2)
R.reset(r)
local function fail() tries=tries+1; return false end
for i=0,5 do R.auto(r,c,'poppy',allow,200+i*30,fail) end
assert(tries==5,'at most three failed attempts')
state.meetings['100:ominis']={npc='ominis',day=100,start=490,finish=550,status='planned'}
assert(not N.greeting_candidate(n,state,snap,allow),'ambiguous plan')
print('PASS: optional native greeting selection, whitelist, bounded retry and one accepted request')
