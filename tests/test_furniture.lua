package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local F=require('lh_furniture')
local s=F.new()
local v={actor='p',map='m',key=false}
local t={actor='p',map='m',key='chair',kind='seat'}
local calls=0
local function yes() calls=calls+1; return true end
local function no() return false end
assert(F.press(s,v,t,0,no,yes) and not s.request)
F.press(s,v,t,0,yes,yes)
assert(s.request and not s.owned and calls==1)
F.press(s,v,t,1,yes,yes); assert(calls==1)
assert(F.poll(s,v,5)==nil)
v.key='chair'; assert(F.poll(s,v,6) and s.owned and not s.request)
F.press(s,v,nil,7,yes,yes); assert(s.request.mode=='exit')
v.key=false; assert(F.poll(s,v,8) and not s.owned)
F.press(s,v,t,9,yes,yes)
assert(F.poll(s,v,30) and not s.request and not s.owned)
F.press(s,v,t,31,yes,yes)
F.poll(s,{actor='other',map='m',key='chair'},32)
assert(not s.request and not s.owned)
print('furniture lifecycle OK')

assert(F.action(nil,{bed=true,own=true},true).kind=='bed')
assert(not F.action(nil,{bed=true,own=false},true))
assert(not F.action(nil,{bed=false,chair=true},true))
assert(F.action(nil,{bed=false,chair=true,sit=true},true).kind=='seat')
assert(not F.action(false,{bed=false,chair=true,sit=true},true))
assert(not F.action(nil,{bed=false,chair=true,sit=true},false))
assert(not F.choose({{distance=100},{distance=110}}))
assert(F.choose({{distance=100},{distance=150}}).distance==100)
