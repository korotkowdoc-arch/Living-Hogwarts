package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local R=require('lh_greetings')
local s=R.new(); local c={stamp=100}; local r={npc='poppy',stamp=98}; local allow={poppy=true}
local n=0
local function yes(id) assert(id=='poppy'); n=n+1; return true end
assert(not R.request(s,c,r,{},0,yes))
assert(not R.request(s,c,r,allow,0,function() return false end))
assert(R.request(s,c,r,allow,0,yes))
assert(not R.request(s,c,r,allow,10,yes))
assert(R.request(s,c,r,allow,30,yes))
assert(n==2)
assert(not R.request(s,{stamp=110},r,allow,60,yes))
R.reset(s); assert(R.request(s,c,r,allow,1,yes))
print('greeting request guards OK')
