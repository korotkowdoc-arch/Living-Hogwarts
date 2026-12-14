package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local Q=require('lh_native_quests')
local q=Q.new()
local spec={authored=true,mission='lh_restoration',step='repair',kind='repair_job_done',reason='target'}
local vanilla={authored=true,mission='main_story',step='repair',kind='repair_job_done'}
local state={active=true,step='repair',complete=false}; local writes=0
local function read(v) return state end
local function complete(v) assert(v==spec); writes=writes+1; state.complete=true; return true end
Q.observe(q,{spec,vanilla},{day=100,minute=480},1,read)
Q.prove(q,{id='other',kind='repair_job_done',day=100,minute=481,reason='wrong'})
assert(not Q.dispatch(q,read,complete))
Q.prove(q,{id='old',kind='repair_job_done',day=100,minute=479,reason='target'})
assert(not Q.dispatch(q,read,complete))
Q.prove(q,{id='real',kind='repair_job_done',day=100,minute=481,reason='target'})
assert(Q.dispatch(q,read,complete)=='confirmed' and writes==1)
Q.prove(q,{id='again',kind='repair_job_done',day=100,minute=482,reason='target'})
assert(not Q.dispatch(q,read,complete))
Q.reset(q); state.complete=false; Q.observe(q,{spec,spec},{day=100,minute=480},1,read)
Q.prove(q,{id='real',kind='repair_job_done',day=100,minute=481,reason='target'}); assert(not Q.dispatch(q,read,complete))
Q.reset(q); Q.observe(q,{spec},{day=100,minute=480},1,read)
Q.prove(q,{id='real',kind='repair_job_done',day=100,minute=481,reason='target'}); state.step='other'
assert(not Q.dispatch(q,read,complete) and writes==1)
print('PASS: authored quest evidence, exact active condition, duplicate and vanilla refusal')
