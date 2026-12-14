package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local I=require('lh_input')
local i=I.new(); local cfg={keys={'Gamepad_LeftThumbstick','Gamepad_RightThumbstick'},hold=1}
assert(I.validate(cfg))
assert(not I.validate({keys={'Gamepad_LeftThumbstick','Gamepad_LeftThumbstick'},hold=1}))
assert(not I.validate({keys={'F1','F2'},hold=1}))
assert(not I.sample(i,2,2,1,true)) -- load must not fire held chord
assert(not I.sample(i,0,0,1,true)); assert(not I.sample(i,1,0.5,1,true))
assert(I.sample(i,1.1,1.2,1,true)); assert(not I.sample(i,2,2,1,true))
assert(not I.sample(i,0,1,1,true)); assert(not I.sample(i,2,2,1,true))
assert(not I.sample(i,0,0,1,true)); assert(I.sample(i,1.1,1.2,1,true))
assert(not I.sample(i,nil,nil,1,false)); assert(not I.sample(i,2,2,1,true))
print('PASS: opt-in native gamepad chord, release gate, one-shot and pause reset')
