package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local E=require('lh_event_routes')
local e=E.new()
local c={stamp=1000}
local snap={map='map',actor='player',travel='foot',combat=false,asleep=false}
local a={id='event_a',actor='actor_a',player='player',map='map',distance=25}
local b={id='event_b',actor='actor_b',player='player',map='map',distance=10}
assert(not E.choose(e,c,snap,{a,b}))
E.loaded(e,a,c); E.loaded(e,b,c)
assert(E.choose(e,c,snap,{a,b})==b)
assert(E.choose(e,c,snap,{a,b,b})==a)
E.ended(e,b); assert(E.choose(e,c,snap,{a,b})==a)
snap.combat=true; assert(not E.choose(e,c,snap,{a})); snap.combat=false
assert(not E.choose(e,{stamp=1181},snap,{a}))
E.loaded(e,a,c)
local dup={id=a.id,actor='duplicate',player='player',map='map',distance=20}
E.loaded(e,dup,c)
assert(not E.choose(e,c,snap,{a}))
E.reset(e); assert(not E.choose(e,c,snap,{a}))
print('PASS: observed event lifecycle, live identity, ambiguity, expiration and combat guard')
