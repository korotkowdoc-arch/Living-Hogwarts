package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local N=require('lh_native_flow')
local cfg={native_dialogue_actions={poppy={custom={asset='StoryGraph /Game/Example.Example',action='choice',total=3,choices={[1]={kind='meeting_plan',activity='study'},[2]={kind='meeting_cancel'}}}}}}
local view={active=true,asset='StoryGraph /Game/Example.Example',actor='player',map='world'}
local raw={npc='poppy',conversation='custom',action='choice',total=3,choice=1}
local c={day=100,minute=480,stamp=144480}
local identity={name='Player',house='ravenclaw'}
local n=N.new()
assert(N.capture(n,c,view,identity,raw,cfg,100))
assert(not N.poll(n,c,view,identity,101))
assert(not N.poll(n,c,{active=false,actor='player',map='world',ready=false},identity,102))
local req=assert(N.poll(n,c,{active=false,actor='player',map='world',ready=true},identity,103))
assert(req.kind=='meeting_plan' and req.activity=='study')
assert(N.capture(n,c,view,identity,raw,cfg,104) and not n.pending)
N.reset(n); raw.choice=2
assert(N.capture(n,c,view,identity,raw,cfg,105))
assert(not N.poll(n,c,{active=false,actor='other',map='world',ready=true},identity,106))
assert(not n.pending)
raw.conversation='vanilla'; assert(not N.capture(n,c,view,identity,raw,cfg,107))
raw.conversation='custom'; raw.action='start'; assert(not N.capture(n,c,view,identity,raw,cfg,108))
raw.action='choice'; view.asset='Different'; assert(not N.capture(n,c,view,identity,raw,cfg,109))
print('PASS: exact authored native choice, dialogue close, duplicate and context rejection')
