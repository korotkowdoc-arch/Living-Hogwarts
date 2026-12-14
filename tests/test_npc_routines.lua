package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local N=require('lh_npc')
local function snap(day,minute,wall,map)
  return {clock={day=day,minute=minute,stamp=day*1440+minute},wall=wall,map=map or 'Castle',travel='foot',combat=false,asleep=false}
end
local function row(id,distance,station)
  return {id=id,map='Castle',distance=distance,station=station,combat=false,sleeping=false,interacting=false,transit=false,waiting=false}
end
local n=N.new()
local state={meetings={}}
local s=snap(20,600,100)
local a,b=row('sebastian',20,'bookshelf'),row('ominis',8,'chair')
N.update(n,s,{a,b})
assert(N.route_candidate(n,state,s).id=='ominis')
assert(#N.history_lines(n,'sebastian')==1)
state.meetings['20:sebastian']={npc='sebastian',day=20,start=590,finish=660,status='planned'}
assert(N.route_candidate(n,state,s).id=='sebastian')
state.meetings['20:ominis']={npc='ominis',day=20,start=590,finish=660,status='planned'}
assert(N.route_candidate(n,state,s)==nil)
state.meetings['20:ominis']=nil
a.interacting=true
N.update(n,s,{a,b})
assert(N.route_candidate(n,state,s)==nil,'must not route to a busy planned partner or another NPC')
a.interacting=nil
N.update(n,s,{a,b})
assert(N.route_candidate(n,state,s)==nil,'unknown is not free')
a.interacting=false
N.update(n,s,{a,a,b})
assert(N.route_candidate(n,state,s)==nil,'ambiguous actor must not be used')
N.update(n,s,{a,b})
assert(N.route_candidate(n,state,snap(20,600,116))==nil,'stale wall time')
assert(N.route_candidate(n,state,snap(20,611,101))==nil,'stale game time')
assert(N.route_candidate(n,state,snap(20,600,101,'Outside'))==nil,'different map')
s.combat=true
assert(N.route_candidate(n,state,s)==nil)
s.combat=false
N.update(n,snap(20,615,120),{a})
assert(#N.history_lines(n,'sebastian')==1,'one observation per half-hour')
N.update(n,snap(20,630,130),{a})
assert(#N.history_lines(n,'sebastian')==2)
N.update(n,snap(27,630,200),{b})
assert(#N.history_lines(n,'sebastian')==0,'old observations expire')
N.reset(n)
assert(#N.history_lines(n,'ominis')==0)
print('NPC routine and waypoint selection checks passed')
