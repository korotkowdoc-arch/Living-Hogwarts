-- Observed daily life. No changes to quests, AI, time, dialogue or game saves.
local L={}
local function validid(v) return type(v)=='string' and #v<=75 and v:match('^[%w_:%-%.]+$')~=nil end
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<100000000 end
local function pos(p) return p and finite(p.x) and finite(p.y) and finite(p.z) end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
local function hash(v)
  local h=0
  for i=1,#v do h=(h*131+v:byte(i))%2147483647 end
  return tostring(h)
end
function L.new() return {previous=nil,walk=nil,rest=nil,recent=nil} end
function L.reset(l) l.previous=nil; l.walk=nil; l.rest=nil; l.recent=nil end
local function event(c,kind,id,fields)
  local e={kind=kind,id=kind..':'..c.day..':'..id,day=c.day,minute=c.minute}
  for k,v in pairs(fields) do e[k]=v end
  return e
end
function L.interaction(l,npc,c)
  if validid(npc) and c then l.recent={npc=npc,stamp=c.stamp} end
end
-- Analytics callback is evidence of a reported choice, never completion or approval.
function L.choice(l,c,npc,conversation,choice,total)
  if not c or not l.recent or not validid(npc) or not validid(conversation) or npc~=l.recent.npc or c.stamp<l.recent.stamp or c.stamp-l.recent.stamp>5 then return nil end
  if type(choice)~='number' or type(total)~='number' or choice~=math.floor(choice) or total~=math.floor(total) or total<1 or total>100 or choice<0 or choice>total then return nil end
  return event(c,'dialogue',hash(npc..':'..conversation..':'..choice),{npc=npc,reason=conversation,score=choice,amount=total})
end
function L.sample(l,s)
  local out={}
  if not s or not s.clock or type(s.clock.stamp)~='number' or s.clock.stamp~=s.clock.stamp or not pos(s.pos) or type(s.map)~='string' or type(s.actor)~='string' or type(s.wall)~='number' or s.wall~=s.wall or math.abs(s.wall)>10000000000 then L.reset(l); return out end
  local p=l.previous; l.previous=s
  local dt=p and s.clock.stamp-p.clock.stamp or 0
  local wall=p and s.wall-p.wall or 0
  if not p or p.actor~=s.actor or p.map~=s.map or p.clock.day~=s.clock.day or dt<0 or dt>5 or wall<0 or wall>6 or distance(p.pos,s.pos)>1500 then
    l.walk=nil; l.rest=nil; l.recent=nil; return out
  end
  local c=s.clock
  -- Only time actually sampled asleep; calendar skips and state loss are not rest.
  if s.asleep==true and p.asleep==true and s.combat==false and p.combat==false and distance(p.pos,s.pos)<100 then
    local r=l.rest or {minutes=0,seconds=0,emitted=false}
    r.minutes=r.minutes+dt; r.seconds=r.seconds+wall
    if not r.emitted and r.minutes>=10 and r.seconds>=20 then
      out[#out+1]=event(c,'routine','rest',{reason='rest',amount=10}); r.emitted=true
    end
    l.rest=r
  else l.rest=nil end
  local a,b=p.companion,s.companion
  if a and b and validid(b.id) and a.id==b.id and pos(a.pos) and pos(b.pos) and s.combat==false and p.combat==false and s.asleep==false and p.asleep==false
    and s.onfoot==true and p.onfoot==true and distance(p.pos,a.pos)<=700 and distance(s.pos,b.pos)<=700 and distance(a.pos,b.pos)<=1500 then
    local w=l.walk
    if not w or w.id~=b.id then w={id=b.id,minutes=0,seconds=0,player=0,npc=0,emitted=false} end
    local player,npc=distance(p.pos,s.pos),distance(a.pos,b.pos)
    if player>=20 and npc>=20 then
      w.minutes=w.minutes+dt; w.seconds=w.seconds+wall; w.player=w.player+player; w.npc=w.npc+npc
    end
    if not w.emitted and w.minutes>=10 and w.seconds>=20 and w.player>=1500 and w.npc>=1500 then
      out[#out+1]=event(c,'social',b.id..':walk',{npc=b.id,activity='walk'}); w.emitted=true
    end
    l.walk=w
  else l.walk=nil end
  return out
end
function L.period(c)
  local m=c.minute
  if m<420 or m>=1320 then return 'Ночное время' end
  if m<540 then return 'Завтрак и подготовка к занятиям' end
  if m>=720 and m<840 then return 'Обеденный перерыв' end
  if m>=1080 and m<1200 then return 'Ужин' end
  if m>=1200 then return 'Свободный вечер' end
  return 'Свободное время'
end
return L
