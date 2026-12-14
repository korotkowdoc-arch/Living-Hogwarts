-- Persistent one-shot binding of an authored quest to the EXACT accepted activity.
-- The domain journal itself reconstructs proof on replay, without a second event log.
local L={}
local function id(v,n) return type(v)=='string' and #v>0 and #v<=(n or 100) and v:match('^[%w_:%-%.]+$')~=nil end
local function own(v) return id(v,64) and v:lower():match('^lh_[%w_]+$')~=nil end
local function minute(n) return type(n)=='number' and n==math.floor(n) and n>=0 and n<1440 end
local function route(a,b,c,d)
  local out={}
  for _,v in ipairs({a,b,c,d}) do if not id(v,60) then return nil end; out[#out+1]=#v..':'..v end
  if #out~=4 then return nil end
  return table.concat(out,':')
end
local function map_key(map)
  if type(map)~='string' then return nil end
  local h=0; for i=1,#map do h=(h*131+map:byte(i))%2147483647 end
  return 'map'..h
end
function L.event(s,c,req,source,ticket)
  if not req or not own(req.mission) or s.quest_links[req.mission:lower()] then return nil end
  local mission=req.mission:lower()
  local e={id='quest_link:'..mission,kind='quest_link',day=c.day,minute=c.minute,reason=mission,activity=req.kind}
  if req.kind=='broom_course' then
    local points=ticket and ticket.points
    if not points or #points~=4 or ticket.day~=c.day then return nil end
    e.subject=route(points[1].id,points[2].id,points[3].id,points[4].id)
    e.spell=map_key(ticket.map)
    if not e.subject or not e.spell then return nil end
  else
    if not source or not id(source.id) or not s.seen[source.id] or source.day~=c.day or source.minute~=c.minute then return nil end
    e.spell=source.id; e.subject=source.subject; e.npc=source.npc
  end
  return e
end
function L.apply(s,e)
  if not own(e.reason) or not minute(e.minute) then return false,'invalid authored quest identity' end
  local m=e.reason:lower(); local t=s.quest_links[m]
  if e.kind=='quest_dispatch' then
    if not t or t.attempted or not t.proof or e.spell~=t.proof or e.id~='quest_dispatch:'..m or e.day<t.proof_day or e.day==t.proof_day and e.minute<t.proof_minute then return false,'missing exact quest proof or repeated dispatch' end
    t.attempted=true; return true
  end
  if e.kind~='quest_link' or t or e.id~='quest_link:'..m then return false,'duplicate or invalid quest link' end
  local k=e.activity
  local link={mission=m,kind=k,day=e.day,minute=e.minute,source=e.spell}
  if k~='broom_course' and (not id(e.spell) or not s.seen[e.spell]) then return false,'missing accepted source' end
  if k=='repair_offer' then
    local v=s.repair_jobs[e.day]
    if not v or v.status~='open' or v.minute~=e.minute or e.spell~='repair_job:'..e.day then return false,'wrong restoration target' end
    link.target=v.target; link.map=v.map
  elseif k=='care_offer' then
    local v=s.care_jobs[e.day]
    if not v or v.status~='open' or v.minute~=e.minute or e.spell~='care_job:'..e.day then return false,'wrong creature care' end
    link.npc=v.npc; link.species=v.species
  elseif k=='contract_offer' then
    local v=id(e.subject) and s.contracts[e.day..':'..e.subject]
    if not v or v.status~='active' or e.spell~='contract_offer:'..e.day..':'..e.subject then return false,'wrong career contract' end
    link.subject=e.subject
  elseif k=='project_offer' then
    local v=id(e.subject) and s.projects[e.subject]
    if not v or v.status~='active' or v.id~=e.spell or v.start~=e.day or v.start_minute~=e.minute then return false,'wrong weekly project' end
    link.subject=e.subject; link.finish=v.finish
  elseif k=='field_offer' then
    local v=s.field_trip
    if not v or v.status~='active' or v.day~=e.day or v.started~=e.spell then return false,'wrong field destination' end
    link.target=v.target; link.map=v.map; link.npc=v.npc
  elseif k=='meeting_plan' then
    local v=id(e.npc) and s.meetings[e.day..':'..e.npc]
    if not v or v.status~='planned' or e.spell~='meet_plan:'..e.day..':'..e.npc then return false,'wrong meeting' end
    link.npc=e.npc
  elseif k=='broom_course' then
    if not id(e.subject,280) or not id(e.spell) or not e.spell:match('^map%d+$') then return false,'invalid authored flight route' end
    link.route=e.subject; link.map=e.spell
  else return false,'unsupported accepted activity' end
  s.quest_links[m]=link
  return true
end
local function matches(s,l,e)
  if l.proof or type(e.day)~='number' or not minute(e.minute) or e.day<l.day or e.day==l.day and e.minute<l.minute then return false end
  if l.kind=='project_offer' then return e.kind=='project_done' and e.day<=l.finish and e.subject==l.subject and e.reason==l.source end
  if e.day~=l.day then return false end
  if l.kind=='repair_offer' then return (e.kind=='repair_job_done' or e.kind=='repair_recovered' and e.amount==1) and e.reason==l.target and e.activity==l.map
  elseif l.kind=='care_offer' then return e.kind=='care_job_done' and e.npc==l.npc and e.spell==l.species
  elseif l.kind=='contract_offer' then return e.kind=='contract_done' and e.subject==l.subject
  elseif l.kind=='field_offer' then return e.kind=='field_done' and e.reason==l.target and e.spell==l.map and e.npc==l.npc and s.field_trip and s.field_trip.started==l.source
  elseif l.kind=='meeting_plan' then return e.kind=='meet_done' and e.npc==l.npc
  elseif l.kind=='broom_course' then return e.kind=='broom_race' and e.reason==l.map and route(e.activity,e.subject,e.spell,e.npc)==l.route end
  return false
end
function L.track(s,e)
  for _,l in pairs(s.quest_links) do
    if matches(s,l,e) then l.proof=e.id; l.proof_day=e.day; l.proof_minute=e.minute end
  end
end
function L.dispatch(s,c,spec)
  local m=spec.mission:lower(); local l=s.quest_links[m]
  if not l or not l.proof or l.attempted then return nil end
  return {id='quest_dispatch:'..m,kind='quest_dispatch',day=c.day,minute=c.minute,reason=m,spell=l.proof}
end
return L
