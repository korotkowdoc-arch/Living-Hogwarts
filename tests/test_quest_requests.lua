package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local R=require('lh_quest_requests')
local P=require('lh_content')
local entries,conditions=P.bindings()
assert(#entries==9 and #conditions==9)
local r=R.new(); local e=entries[1]; local calls=0
local view={active=true,step='request',complete=false,request=1,result=0}
local function read(s) if s==e then return view end end
local function claim(s) assert(s==e and view.result==0); view.result=3; return true end
local function run(s) assert(s==e and view.result==3); calls=calls+1; return true end
local function finish(s,v) assert(s==e and view.result==3); view.result=v; return true end
assert(R.poll(r,entries,read,claim,run,finish)=='accepted' and view.result==1 and calls==1)
R.reset(r); assert(not R.poll(r,entries,read,claim,run,finish))
view.result=0; assert(R.poll(r,{e,e},read,claim,run,finish)==nil and calls==1)
R.reset(r); assert(R.poll(r,entries,read,claim,function() return false end,finish)=='unavailable' and view.result==2)
R.reset(r); view.result=0; assert(R.poll(r,entries,read,claim,function() error('interruption') end,finish)=='dispatch_unconfirmed' and view.result==3)
R.reset(r); assert(not R.poll(r,entries,read,claim,run,finish))
local vanilla={authored=true,mission='main_story',step='request',request=e.request,result=e.result,kind=e.kind}
assert(not R.poll(r,{vanilla},function() return view end,claim,run,finish))
print('PASS: authored quest request ownership, one-shot claim, unavailable, interrupted and duplicate refusal')
