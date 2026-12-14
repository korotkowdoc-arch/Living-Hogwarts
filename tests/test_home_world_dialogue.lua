package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local H=require('lh_home'); local W=require('lh_world'); local D=require('lh_dialogue'); local C=require('lh_core')
local h=H.new(); local c=C.clock(1890,10,6,1320); local morning=C.clock(1890,10,7,420)
local bed={actor='bed',player='p',map='m'}
local calls=0
local function dispatch(m,b) calls=calls+1; return m==540 and b==bed end
assert(H.minutes(c)==540 and not H.minutes(morning))
assert(H.request(h,c,bed,1,dispatch)); assert(not H.request(h,c,bed,2,dispatch)); assert(calls==1)
local e=assert(H.poll(h,morning,{actor='p',map='m'},10))
local s=C.new('ravenclaw'); assert(C.apply(s,e) and s.home_waits[morning.day]==540 and next(s.routine)==nil)
assert(not C.apply(s,e)); assert(H.request(h,c,bed,20,dispatch)); assert(not H.poll(h,morning,{actor='other',map='m'},21))
local w=W.new(); local v={id='event1',actor='a',player='p',map='m'}
W.before(w,v,c); assert(not W.after(w,{id='other',actor='a',player='p',map='m'},c))
W.before(w,v,c); assert(C.apply(s,assert(W.after(w,v,c))))
assert(next(s.reputation)==nil)
local d=D.new(); local asset={key='asset'}
assert(D.request(d,c,'poppy',asset,1,function() return true end))
assert(D.poll(d,c,{active=true,asset='asset'},2)=='started')
assert(D.poll(d,c,{active=false},3)=='closed')
assert(not d.pending)
assert(not D.request(d,c,'poppy',{},1,function() error('invalid dispatch') end))
assert(D.request(d,c,'poppy',asset,1,function() return true end))
assert(D.poll(d,c,{active=true,asset='asset'},12)=='unconfirmed')
assert(H.request(h,c,bed,20,dispatch))
assert(not H.poll(h,morning,{actor='p',map='m'},51))
W.before(w,v,c); W.before(w,v,c)
assert(not W.after(w,v,c)); assert(not W.after(w,v,c))
W.before(w,v,c); assert(W.after(w,v,c))
print('PASS: confirmed native wait, event context pairing, native dialogue lifecycle')

local sc=C.new('ravenclaw'); sc.relationships.poppy={trust=12}; local variants={{id='base',path='/Game/Base'},{id='friend',path='/Game/Friend',min_trust=10,priority=1},{id='graduate',path='/Game/Graduate',graduate=true,priority=2}}
assert(D.select(variants,sc,c,'poppy').id=='friend')
sc.academy.completed=true; assert(D.select(variants,sc,c,'poppy').id=='graduate')
assert(not D.select({{id='a',path='/Game/A'},{id='b',path='/Game/B'}},sc,c,'poppy'))
