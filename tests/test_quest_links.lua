package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local L=require('lh_quest_links')
local Q=require('lh_native_quests')
local s={quest_links={},seen={},field_trip={status='active',day=100,started='field_offer:100:1',target='bridge',map='123'}}
local c={day=100,minute=480}; local req={mission='lh_expedition',kind='field_offer'}
local source={id='field_offer:100:1',day=100,minute=480}
s.seen[source.id]=true
local e=assert(L.event(s,c,req,source)); assert(L.apply(s,e)); assert(not L.apply(s,e))
local function finish(id,target,day)
  L.track(s,{id=id,kind='field_done',day=day or 100,minute=500,reason=target,spell='123'})
end
finish('wrong','hill'); assert(not s.quest_links.lh_expedition.proof)
finish('tomorrow','bridge',101); assert(not s.quest_links.lh_expedition.proof)
s.field_trip.started='field_offer:100:2'; finish('different','bridge'); assert(not s.quest_links.lh_expedition.proof)
s.field_trip.started=source.id; finish('right','bridge'); assert(s.quest_links.lh_expedition.proof=='right')
local spec={authored=true,linked=true,mission='lh_expedition',step='work',kind='field_done'}
local q=Q.new()
local function read() return {active=true,step='work',complete=false} end
Q.observe(q,{spec},c,0,function() error('uninstalled linked content must be inert') end)
L.track(s,{id='legacy',kind='field_done',day=100})
Q.queue_links(q,{spec},s,read)
local calls=0
local function before(v) return L.apply(s,assert(L.dispatch(s,{day=100,minute=501},v))) end
assert(Q.dispatch(q,read,function() calls=calls+1; return true end,before)=='confirmed' and calls==1)
Q.reset(q); Q.queue_links(q,{spec},s,read)
assert(not Q.dispatch(q,read,function() calls=calls+1; return true end,before) and calls==1)
local ticket={day=100,map='world',points={{id='a'},{id='b'},{id='c'},{id='d'}}}
local flight={mission='lh_flight',kind='broom_course'}
assert(L.apply(s,assert(L.event(s,c,flight,nil,ticket))))
local link=s.quest_links.lh_flight
L.track(s,{id='bad',kind='broom_race',day=100,minute=490,reason=link.map,activity='a',subject='b',spell='c',npc='x'})
assert(not link.proof)
L.track(s,{id='good',kind='broom_race',day=100,minute=490,reason=link.map,activity='a',subject='b',spell='c',npc='d'})
assert(link.proof=='good')
print('PASS: exact accepted target/route, replay-derived proof and durable no-repeat receipt')
