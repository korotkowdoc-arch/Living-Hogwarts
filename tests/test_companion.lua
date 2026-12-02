package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local M=require('lh_companion')
local s=M.new()
local c={safe=true,disabled=false,forced=false,any=false,following=false,target='poppy',unlocked={poppy='Poppy'}}
local calls={}
local function dispatch(raw,enable) calls[#calls+1]={raw,enable}; return true end
assert(not M.request(s,c,'sebastian',1,dispatch)); assert(#calls==0)
c.forced=true; assert(not M.request(s,c,'poppy',1,dispatch)); c.forced=false
c.disabled=true; assert(not M.request(s,c,'poppy',1,dispatch)); c.disabled=false
c.any=true; assert(not M.request(s,c,'poppy',1,dispatch)); c.any=false
assert(M.request(s,c,'poppy',1,dispatch)); assert(#calls==1 and calls[1][1]=='Poppy' and calls[1][2])
assert(not s.owned); assert(not M.request(s,c,'poppy',2,dispatch)); assert(#calls==1)
assert(not M.poll(s,c,3)); c.primary='poppy'; c.following=true; c.any=true
assert(M.poll(s,c,4) and s.owned.id=='poppy')
assert(M.request(s,c,nil,5,dispatch)); assert(#calls==2 and calls[2][2]==false)
c.primary=nil;c.following=false;c.any=false; assert(M.poll(s,c,6)); assert(not s.owned and not s.pending)
assert(M.request(s,c,'poppy',10,dispatch)); assert(M.poll(s,c,25)); assert(not s.pending and not s.owned and #calls==3)
assert(M.request(s,c,'poppy',30,dispatch)); c.forced=true; assert(M.poll(s,c,31)); assert(not s.pending and not s.owned)
M.reset(s); assert(not s.pending and not s.owned)
print('PASS: companion unlock gate, forced/disabled exclusion, explicit dispatch, acknowledgement, release, timeout, no automatic retry')
