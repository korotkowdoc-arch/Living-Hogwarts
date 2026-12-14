package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local B=require('lh_beasts'); local S=require('lh_school'); local C=require('lh_core'); local M=require('lh_magic')
local st=C.new('gryffindor'); local b=B.new()
local c=assert(C.clock(1890,10,8,850))
local v={uid=7,type='niffler',sanctuary=true,ready=true,cooldown=false}
local G={creature_state=function() return v end,creature_from_actor=function() return v end,is_player_id=function(id) return id=='player' end}
assert(C.apply(st,assert(M.assignment(c,C.active(c)))))
B.before(b,{},'other',G,c); assert(not B.after(b,{},'other',G,c))
B.before(b,{},'player',G,c); assert(not B.after(b,{},'player',G,c))
B.before(b,{},'player',G,c); v.ready=false; v.cooldown=true
local e=assert(B.after(b,{},'player',G,c)); assert(C.apply(st,B.event(e,c)))
assert(not M.completion(st,c,'beasts'))
assert(C.apply(st,B.event(assert(B.effect({},'beastfeed',G)),c)))
assert(not M.completion(st,c,'beasts')) -- same animal
v.uid=8; assert(C.apply(st,B.event(assert(B.effect({},'beastpettingbrush',G)),c)))
assert(C.apply(st,assert(M.completion(st,c,'beasts'))))
assert(not S.qualification(st,c,'beasts'))
for day=c.day+7,c.day+14,7 do
  local k=day..':beasts:care'
  assert(C.apply(st,{kind='assignment',id='assign:'..k,day=day,minute=850,subject='beasts',reason='care'}))
  assert(C.apply(st,{kind='assignment_done',id='done:'..k,day=day,minute=860,subject='beasts',reason='care',amount=5}))
end
local q=assert(S.qualification(st,assert(C.clock(1890,10,22,870)),'beasts')); assert(C.apply(st,q)); assert(st.qualifications.beasts==1)
assert(not C.apply(st,q)); assert(not S.qualification(st,c,'beasts'))
v.sanctuary=false; assert(not B.effect({},'beastfeed',G))
print('PASS: creature identity, harvest transition, distinct creature practical, qualification thresholds')
