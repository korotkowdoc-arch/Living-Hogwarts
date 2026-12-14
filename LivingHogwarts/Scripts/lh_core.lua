-- Pure Lua domain model; no Unreal objects or filesystem access.
local M = {}
local Contracts=require('lh_contracts')
local NPC=require('lh_npc')
local Terms=require('lh_terms')
local Bonds=require('lh_bonds')
local Classwork=require('lh_classwork')
local Projects=require('lh_projects')
local Mastery=require('lh_mastery')
local Wages=require('lh_wages')
local Routines=require('lh_routines')
local Teacher=require('lh_teacher')
local NPCActivities=require('lh_npc_activities')
local Lumos=require('lh_lumos')
local Utility=require('lh_utility')
local QuestLinks=require('lh_quest_links')
local RepairJobs=require('lh_repair_jobs')
local CareJobs=require('lh_care_jobs')
local BroomCourse=require('lh_broom_course')
local Travel=require('lh_travel')
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function validid(s) return type(s)=='string' and #s<=100 and s:match('^[%w_:%-%.]+$')~=nil end
local function integer(x) return type(x)=='number' and x==math.floor(x) and math.abs(x)<1000000000 end
local function bounded(x,a,b) return integer(x) and x>=a and x<=b end
local function leap(y) return y%4==0 and (y%100~=0 or y%400==0) end
function M.clock(y,m,d,minute)
  if not (bounded(y,1800,2100) and bounded(m,1,12) and bounded(minute,0,1439)) then return nil end
  local months={31,leap(y) and 29 or 28,31,30,31,30,31,31,30,31,30,31}
  if not bounded(d,1,months[m]) then return nil end
  local z=0
  for i=1800,y-1 do z=z+(leap(i) and 366 or 365) end
  for i=1,m-1 do z=z+months[i] end
  z=z+d-1
  return {day=z,weekday=(z+3)%7,minute=minute,stamp=z*1440+minute,date=string.format('%04d-%02d-%02d',y,m,d)}
end
-- weekday: Sunday=0. 1800-01-01 was Wednesday.
M.lessons=require('lh_timetable').lessons
M.houses={'gryffindor','slytherin','ravenclaw','hufflepuff'}
local houses={} for _,h in ipairs(M.houses) do houses[h]=true end
local subjects={} for _,day in pairs(M.lessons) do for _,l in ipairs(day) do subjects[l[3]]=true end end
local activities={study={2,1},meal={1,1},walk={2,2},adventure={4,3},help={5,2},conflict={-6,-3},relax={2,1}}
function M.new(house)
  assert(houses[house],'invalid house')
  return {house=house,points={gryffindor=0,slytherin=0,ravenclaw=0,hufflepuff=0},xp={},attendance={},relationships={},letters={},seen={},clock=nil,notifications={},meals=0,spells={},presence={},explored={},encounters={},practice={},reputation={},assignments={},assignment_progress={},assignment_advanced={},repairs={},repair_daily={},interactions={},successful={},dark_casts=0,crafts={},career={},career_daily={},trade={},trade_count=0,trade_daily={},trade_daily_count={},expenses={},expense_daily={},routine={},dialogue={},dialogue_events={},dialogue_effects={},beast_care={},qualifications={},meal_periods={},food_used={},food_daily={},flight={metres=0,seconds=0,segments=0},landmarks={},field_trip=nil,field_daily={},field_counts={},field_visits={},purchases={},foraged={},sold_items={},contracts={},meetings={},constellations={},home_waits={},world_events={},station_days={},classwork={},class_grades={},projects={},project_completions={},mastery={},wages={},wage_daily={},npc_routines={},routine_daily={},bed_sleeps={},broom_courses={},broom_records={},journey_daily={},journeys={},journey_totals={foot={count=0,metres=0,seconds=0},broom={count=0,metres=0,seconds=0},mount_ground={count=0,metres=0,seconds=0},mount_air={count=0,metres=0,seconds=0}},supervised={},npc_tasks={},lumos_days={},lumos_total=0,utility={revelio={},disillusionment={}},quest_links={},repair_jobs={},repair_routes={},care_jobs={},academy=Terms.new()}
end
function M.active(c,s)
  if s and s.academy and s.academy.completed then return nil end
  for _,l in ipairs(M.lessons[c.weekday] or {}) do if c.minute>=l[1] and c.minute<l[2] then return l end end
end
function M.next_lesson(c,s)
  if s and s.academy and s.academy.completed then return nil end
  for offset=0,7 do
    for _,l in ipairs(M.lessons[(c.weekday+offset)%7] or {}) do
      if offset>0 or l[1]>c.minute then return l,offset end
    end
  end
end
function M.tick(s,c)
  assert(c and integer(c.stamp),'invalid clock')
  local previous=s.clock
  s.clock=c
  if not previous or previous.day~=c.day or c.stamp<previous.stamp then s.notifications={} end
  local l=M.active(c,s)
  if not l then return nil end
  local key=c.day..':'..l[3]
  if s.notifications[key] then return nil end
  -- Bounded in-memory notifications, not a fictional attendance record.
  s.notifications[key]=true
  return l[4]..' — занятие по расписанию'
end
local function add(t,k,n) t[k]=(t[k] or 0)+n end
local function social(s,npc,activity,day)
  local r=s.relationships[npc] or {trust=0,affection=0,memory={},last={}}
  local k=day..':'..activity
  if r.last[k] then return false end
  local a=activities[activity]
  r.trust=clamp(r.trust+a[1],-100,100); r.affection=clamp(r.affection+a[2],-100,100)
  r.last[k]=true; r.memory[#r.memory+1]={day=day,activity=activity}
  if #r.memory>30 then table.remove(r.memory,1) end
  s.relationships[npc]=r
  -- Internal friendship milestone, not an actual letter written by a game NPC.
  if r.trust>=10 and not s.letters[npc] then s.letters[npc]={kind='invitation',day=day,read=false} end
  return true
end
local function assignment_reason(subject)
  if subject=='beasts' then return 'care'
  elseif subject=='potions' or subject=='herbology' then return 'craft'
  elseif subject=='charms' or subject=='defence' or subject=='transfiguration' then return 'practice' end
end
local function track_assignment(s,e)
  local token
  if e.kind=='spell' and e.spell~='avada_kedavra' and e.spell~='crucio' and e.spell~='imperio' then token=e.spell
  elseif e.kind=='craft' then token=e.reason
  elseif e.kind=='beast_care' then token=e.npc end
  local reason=token and assignment_reason(e.subject)
  if not reason then return end
  local k=e.day..':'..e.subject..':'..reason
  local p=s.assignment_progress[k]
  if p and s.assignments[k]=='open' then p[token]=true end
end
local function field_match(t,e)
  return t and t.status=='active' and t.day==e.day and t.target==e.reason and t.map==e.spell and t.activity==e.activity and t.npc==e.npc
end
-- Only feed domain events after the game adapter has verified the corresponding action.
-- event IDs are stable across retries; all state changes happen after validation.
function M.apply(s,e)
  if type(e)~='table' or not validid(e.id) or not validid(e.kind) or not bounded(e.day,0,110000) then return false,'invalid event' end
  if s.seen[e.id] then return false,'duplicate' end
  if e.kind=='lesson' then
    if not subjects[e.subject] or not bounded(e.minute,0,1439) or not bounded(e.score,0,100) then return false,'invalid lesson' end
    local day=(e.day+3)%7
    local l=M.active{weekday=day,minute=e.minute}
    if not l or l[3]~=e.subject then return false,'outside lesson' end
    local k=e.day..':'..e.subject
    if s.attendance[k] then return false,'already attended' end
    s.attendance[k]=e.score; add(s.xp,e.subject,5+math.floor(e.score/20)); add(s.points,s.house,math.floor(e.score/20))
  elseif e.kind=='presence' then
    if not subjects[e.subject] or not bounded(e.minute,0,1439) or not bounded(e.amount,10,60) then return false,'invalid presence' end
    local l=M.active{weekday=(e.day+3)%7,minute=e.minute}
    if not l or l[3]~=e.subject then return false,'outside lesson' end
    local k=e.day..':'..e.subject
    if s.presence[k] then return false,'already present' end
    s.presence[k]=e.amount
    add(s.points,s.house,2); add(s.xp,e.subject,2)
  elseif e.kind=='classwork' or e.kind=='class_grade' then
    if not subjects[e.subject] or not bounded(e.minute,0,1439) then return false,'invalid classroom subject or time' end
    local lesson=M.active({weekday=(e.day+3)%7,minute=e.minute},s)
    local ok,err=Classwork.apply(s,e,lesson); if not ok then return false,err end
  elseif e.kind=='supervised' then
    if not subjects[e.subject] or not bounded(e.minute,0,1439) then return false,'invalid supervised subject or time' end
    local lesson=M.active({weekday=(e.day+3)%7,minute=e.minute},s)
    local ok,err=Teacher.apply(s,e,lesson); if not ok then return false,err end
  elseif e.kind=='explore' then
    if not validid(e.reason) then return false,'invalid location' end
    if s.explored[e.reason] then return false,'already explored' end
    s.explored[e.reason]=e.day
  elseif e.kind=='encounter' then
    if not validid(e.npc) or not bounded(e.amount,3,60) then return false,'invalid encounter' end
    local k=e.day..':'..e.npc
    if s.encounters[k] then return false,'already encountered' end
    s.encounters[k]=e.amount
    -- Presence alone is not consent, friendship or a completed social activity.
  elseif e.kind=='interaction' then
    if not validid(e.npc) then return false,'invalid npc' end
    local k=e.day..':'..e.npc
    if s.interactions[k] then return false,'already interacted' end
    s.interactions[k]=true
    local r=s.relationships[e.npc] or {trust=0,affection=0,memory={},last={}}
    r.memory[#r.memory+1]={day=e.day,activity='interaction'}
    if #r.memory>30 then table.remove(r.memory,1) end
    s.relationships[e.npc]=r
  elseif e.kind=='practice' then
    if not validid(e.spell) or not subjects[e.subject] then return false,'invalid practice' end
    local k=e.day..':'..e.spell
    if (s.practice[k] or 0)>=20 then return false,'daily practice cap' end
    add(s.practice,k,1)
    -- Attempt is recorded separately; successful spell XP requires a completion event.
  elseif e.kind=='assignment' or e.kind=='assignment_v2' or e.kind=='assignment_advanced' then
    if not subjects[e.subject] or not validid(e.reason) then return false,'invalid assignment' end
    local k=e.day..':'..e.subject..':'..e.reason
    if s.assignments[k] then return false,'already assigned' end
    if e.kind=='assignment_v2' or e.kind=='assignment_advanced' then
      if assignment_reason(e.subject)~=e.reason or not bounded(e.minute,0,1439) then return false,'invalid curriculum' end
      local l=M.active{weekday=(e.day+3)%7,minute=e.minute}
      if e.kind=='assignment_advanced' then
        if not s.academy.completed then return false,'advanced practical requires graduation' end
        s.assignment_advanced[k]=true
      elseif not l or l[3]~=e.subject then return false,'outside scheduled practical' end
      s.assignment_progress[k]={}
    end
    s.assignments[k]='open'
  elseif e.kind=='assignment_done' or e.kind=='assignment_done_v2' then
    if not subjects[e.subject] or not validid(e.reason) or not bounded(e.amount,0,30) then return false,'invalid assignment result' end
    local k=e.day..':'..e.subject..':'..e.reason
    if s.assignments[k]~='open' then return false,'no open assignment' end
    local p=s.assignment_progress[k]
    if e.kind=='assignment_done_v2' then
      if not p or e.amount~=5 then return false,'missing practical evidence' end
      local n=0 for _ in pairs(p) do n=n+1 end
      if n<2 then return false,'practical incomplete' end
    elseif p then return false,'legacy event cannot finish new practical' end
    s.assignments[k]='done'; add(s.xp,e.subject,e.amount); if not s.assignment_advanced[k] then add(s.points,s.house,3) end
  elseif e.kind=='craft' then
    if (e.subject~='potions' and e.subject~='herbology') or not validid(e.reason) or not bounded(e.amount,1,1000) then return false,'invalid craft' end
    local k=e.subject..':'..e.reason
    add(s.crafts,k,e.amount)
    local day=e.day..':'..e.subject
    local bonus=math.max(0,math.min(3,30-(s.career_daily[day] or 0)))
    add(s.career_daily,day,bonus); add(s.xp,e.subject,bonus); add(s.career,e.subject,bonus)
    s.successful[day]=s.successful[day] or {}; s.successful[day][e.reason]=true
  elseif e.kind=='beast_care' then
    if e.subject~='beasts' or not validid(e.npc) or not validid(e.spell) or (e.reason~='feed' and e.reason~='brush' and e.reason~='harvest') then return false,'invalid beast care' end
    local k=e.day..':'..e.npc..':'..e.reason
    if s.beast_care[k] then return false,'daily creature activity cap' end
    s.beast_care[k]=e.spell
    local day=e.day..':beasts'
    local bonus=math.max(0,math.min(2,20-(s.career_daily[day] or 0)))
    add(s.career_daily,day,bonus); add(s.xp,'beasts',bonus); add(s.career,'beasts',bonus)
    s.successful[day]=s.successful[day] or {}
    s.successful[day][e.npc]=true
  elseif e.kind=='qualification' then
    if not subjects[e.subject] or e.subject=='astronomy' or not bounded(e.amount,1,3) or e.amount~=(s.qualifications[e.subject] or 0)+1 then return false,'invalid qualification' end
    local days,seen=0,{}
    for k,v in pairs(s.assignments) do
      local day,sub=k:match('^(%d+):([^:]+):')
      if sub==e.subject and v=='done' and not seen[day] then seen[day]=true; days=days+1 end
    end
    if days<3*e.amount or (s.xp[e.subject] or 0)<15*e.amount then return false,'qualification requirements not met' end
    s.qualifications[e.subject]=e.amount; add(s.points,s.house,5*e.amount)
  elseif e.kind=='contract_offer' or e.kind=='contract_done' then
    local ok,err=Contracts.apply(s,e); if not ok then return false,err end
  elseif e.kind=='project_offer' or e.kind=='project_done' then
    local ok,err=Projects.apply(s,e); if not ok then return false,err end
  elseif e.kind=='wage_intent' or e.kind=='wage_paid' then
    local ok,err=Wages.apply(s,e); if not ok then return false,err end
  elseif e.kind=='purchase' or e.kind=='forage' then
    if not validid(e.reason) or not bounded(e.amount,1,100000) then return false,'invalid inventory event' end
    if e.kind=='purchase' then add(s.purchases,e.reason,e.amount)
    else
      add(s.foraged,e.reason,e.amount)
      local day=e.day..':forage'
      local bonus=math.max(0,math.min(1,15-(s.career_daily[day] or 0)))
      add(s.career_daily,day,bonus); add(s.career,'forage',bonus)
    end
  elseif e.kind=='repair_job' or e.kind=='repair_job_done' or e.kind=='repair_route' or e.kind=='repair_route_done' or e.kind=='repair_recovered' then
    local ok,err=RepairJobs.apply(s,e); if not ok then return false,err end
  elseif e.kind=='care_job' or e.kind=='care_job_done' then
    local ok,err=CareJobs.apply(s,e); if not ok then return false,err end
  elseif e.kind=='quest_link' or e.kind=='quest_dispatch' then
    local ok,err=QuestLinks.apply(s,e); if not ok then return false,err end
  elseif e.kind=='utility_use' then
    local ok,err=Utility.apply(s,e); if not ok then return false,err end
    add(s.xp,'charms',1)
  elseif e.kind=='lumos_use' then
    local ok,err=Lumos.apply(s,e); if not ok then return false,err end
    add(s.xp,'charms',1)
  elseif e.kind=='repair' then
    if not validid(e.reason) or e.spell~='reparo' or e.subject~='charms' then return false,'invalid repair' end
    local key=e.day..':'..e.reason
    if s.repair_daily[key] then return false,'already repaired today' end
    s.repair_daily[key]=true; add(s.repairs,e.reason,1)
    local day=e.day..':artificer'
    local bonus=math.max(0,math.min(2,20-(s.career_daily[day] or 0)))
    add(s.career_daily,day,bonus); add(s.career,'artificer',bonus)
  elseif e.kind=='expense' then
    if not validid(e.reason) or not bounded(e.amount,1,100000) then return false,'invalid expense' end
    add(s.expenses,e.reason,e.amount)
    s.expense_daily[e.reason]=s.expense_daily[e.reason] or {}
    add(s.expense_daily[e.reason],e.day,e.amount)
  elseif e.kind=='trade' then
    if not validid(e.reason) or not bounded(e.amount,1,99999999) or (e.npc~=nil and (not validid(e.npc) or not bounded(e.score,1,100000))) then return false,'invalid trade' end
    add(s.trade,e.reason,e.amount); s.trade_count=s.trade_count+1
    add(s.trade_daily,e.day,e.amount); add(s.trade_daily_count,e.day,1)
    if e.npc then add(s.sold_items,e.npc,e.score) end
    local day=e.day..':trade'
    local bonus=math.max(0,math.min(2,20-(s.career_daily[day] or 0)))
    add(s.career_daily,day,bonus); add(s.career,'trade',bonus)
  elseif e.kind=='reputation' then
    if not validid(e.reason) or not bounded(e.amount,-20,20) then return false,'invalid reputation' end
    s.reputation[e.reason]=clamp((s.reputation[e.reason] or 0)+e.amount,-100,100)
  elseif e.kind=='spell' then
    if not validid(e.spell) or not subjects[e.subject] then return false,'invalid spell' end
    local k=e.day..':'..e.spell
    if (s.spells[k] or 0)>=20 then return false,'daily practice cap' end
    add(s.spells,k,1); add(s.xp,e.subject,1)
    local group=e.day..':'..e.subject
    s.successful[group]=s.successful[group] or {}
    s.successful[group][e.spell]=true
    if e.spell=='avada_kedavra' or e.spell=='crucio' or e.spell=='imperio' then s.dark_casts=s.dark_casts+1 end
  elseif e.kind=='routine' then
    if e.reason~='rest' or not bounded(e.amount,10,60) then return false,'invalid routine' end
    local k=e.day..':'..e.reason
    if s.routine[k] then return false,'daily routine already recorded' end
    s.routine[k]=e.amount
  elseif e.kind=='dialogue' then
    if not validid(e.npc) or not validid(e.reason) or not bounded(e.amount,1,100) or not bounded(e.score,0,e.amount) then return false,'invalid dialogue choice' end
    local k=e.day..':'..e.npc..':'..e.reason..':'..e.score
    if s.dialogue[k] then return false,'duplicate choice' end
    s.dialogue[k]=e.amount
    s.dialogue_events[e.id]={npc=e.npc,day=e.day,minute=e.minute,conversation=e.reason,score=e.score,amount=e.amount}
    local r=s.relationships[e.npc] or {trust=0,affection=0,memory={},last={}}
    r.memory[#r.memory+1]={day=e.day,activity='dialogue',conversation=e.reason,choice=e.score}
    if #r.memory>30 then table.remove(r.memory,1) end
    s.relationships[e.npc]=r
  elseif e.kind=='dialogue_effect' then
    local ok,err=Bonds.apply(s,e); if not ok then return false,err end
  elseif e.kind=='academy_start' or e.kind=='academy_term' then
    local ok,err=Terms.apply(s,e); if not ok then return false,err end
    if e.kind=='academy_term' then add(s.points,s.house,5*e.amount) end
  elseif e.kind=='station_life' then
    if (e.reason~='library' and e.reason~='lounge' and e.reason~='dining') or not bounded(e.amount,5,60) then return false,'invalid station routine' end
    local k=e.day..':'..e.reason
    if s.station_days[k] then return false,'already recorded' end
    s.station_days[k]=e.amount
  elseif e.kind=='station_meeting' then
    local t=validid(e.npc) and s.meetings[e.day..':'..e.npc]
    local r=validid(e.npc) and s.relationships[e.npc]
    if not t or not r or (e.activity~='study' and e.activity~='meal' and e.activity~='relax') or not NPC.accepts(t,e.activity) or not bounded(e.minute,t.start,t.finish) then return false,'no matching planned station meeting' end
    r.memory[#r.memory+1]={day=e.day,activity='station_meeting',station_activity=e.activity}
    if #r.memory>30 then table.remove(r.memory,1) end
  elseif e.kind=='home_wait' then
    if e.reason~='morning' or not bounded(e.amount,1,660) or not bounded(e.minute,420,430) or s.home_waits[e.day] then return false,'invalid morning wait' end
    s.home_waits[e.day]=e.amount
  elseif e.kind=='bed_sleep' then
    if e.id~='bed_sleep:'..e.day or e.reason~='own_bed' or e.amount~=60 or not bounded(e.minute,0,1439) or s.bed_sleeps[e.day] then return false,'invalid sleep result' end
    s.bed_sleeps[e.day]=e.minute
  elseif e.kind=='broom_course' or e.kind=='broom_race' then
    if not bounded(e.amount,200,50000) or not bounded(e.score,10,900) or not bounded(e.minute,0,1439) then return false,'invalid course result' end
    local record_key
    if e.kind=='broom_race' then
      if not validid(e.reason) or not e.reason:match('^map%d+$') or not validid(e.activity) or not validid(e.subject) or not validid(e.spell) or not validid(e.npc) or e.activity==e.subject or e.activity==e.spell or e.activity==e.npc or e.subject==e.spell or e.subject==e.npc or e.spell==e.npc then return false,'invalid race anchors' end
      record_key=BroomCourse.key(e.reason,e.activity,e.subject,e.spell,e.npc)
    elseif e.reason~='three_landmarks' then return false,'invalid course type' end
    local t=s.broom_courses[e.day] or {count=0,best=900,metres=0}
    if t.count>=3 then return false,'daily course cap' end
    t.count=t.count+1; t.best=math.min(t.best,e.score); t.metres=t.metres+e.amount; s.broom_courses[e.day]=t
    if record_key then
      local r=s.broom_records[record_key] or {map=e.reason,start=e.activity,a=e.subject,b=e.spell,c=e.npc,best=e.score,count=0}
      r.count=r.count+1; r.best=math.min(r.best,e.score); r.last=e.score; s.broom_records[record_key]=r
    end
    s.career.flight=(s.career.flight or 0)+3
  elseif e.kind=='journey' then
    local ok,err=Travel.apply(s,e); if not ok then return false,err end
  elseif e.kind=='world_seen' then
    if not validid(e.reason) then return false,'invalid world event' end
    local k=e.day..':'..e.reason
    if s.world_events[k] then return false,'already witnessed' end
    s.world_events[k]=true
  elseif e.kind=='npc_task' or e.kind=='npc_task_seen' then
    local ok,err=NPCActivities.apply(s,e); if not ok then return false,err end
  elseif e.kind=='npc_routine' then
    local ok,err=Routines.apply(s,e); if not ok then return false,err end
  elseif e.kind=='meet_plan' or e.kind=='meet_plan_routine' or e.kind=='meet_plan_window' or e.kind=='meet_cancel' or e.kind=='meet_done' then
    local ok,err=NPC.apply(s,e); if not ok then return false,err end
    if e.kind=='meet_done' then
      local r=s.relationships[e.npc]
      if r then
        r.memory[#r.memory+1]={day=e.day,activity='meeting'}
        if #r.memory>30 then table.remove(r.memory,1) end
      end
    end
  elseif e.kind=='astronomy' then
    if e.subject~='astronomy' or not validid(e.reason) or s.constellations[e.reason] then return false,'invalid or duplicate constellation' end
    s.constellations[e.reason]=e.day; add(s.xp,'astronomy',5); add(s.points,s.house,2)
  elseif e.kind=='field_offer' or e.kind=='field_offer_chain' then
    if not validid(e.reason) or not validid(e.spell) or not bounded(e.amount,40,1000) or not bounded(e.minute,0,1439) then return false,'invalid field target' end
    if (e.activity=='companion' and not validid(e.npc)) or (e.activity=='solo' and e.npc~=nil) or (e.activity~='companion' and e.activity~='solo') then return false,'invalid field companion' end
    local chain=e.kind=='field_offer_chain'
    if chain and (s.academy.completed or (s.field_counts[e.day] or 0)>=3) then return false,'invalid school expedition leg' end
    if (s.field_daily[e.day] and not s.academy.completed and not chain) or s.field_visits[e.day..':'..e.spell..':'..e.reason] or (s.field_trip and s.field_trip.day==e.day and s.field_trip.status=='active') then return false,'already assigned or visited today' end
    s.field_trip={status='active',day=e.day,target=e.reason,map=e.spell,activity=e.activity,npc=e.npc,started=e.id,distance=e.amount,ordinal=(s.field_counts[e.day] or 0)+1,chain=chain}
  elseif e.kind=='field_cancel' then
    if not field_match(s.field_trip,e) then return false,'no matching field trip' end
    s.field_trip.status='cancelled'
  elseif e.kind=='field_done' then
    if not field_match(s.field_trip,e) or (s.field_daily[e.day] and not s.academy.completed and not s.field_trip.chain) or (s.field_trip.chain and (s.field_counts[e.day] or 0)>=3) or s.field_visits[e.day..':'..e.spell..':'..e.reason] or not bounded(e.amount,30,100000) or not bounded(e.score,15,100000) then return false,'invalid field completion' end
    s.field_trip.status='done'; s.field_daily[e.day]=true
    add(s.field_counts,e.day,1); s.field_visits[e.day..':'..e.spell..':'..e.reason]=true
    s.landmarks[e.spell..':'..e.reason]=e.day
    add(s.career,'explorer',3)
    if s.field_counts[e.day]==1 then add(s.points,s.house,2) end
    if e.activity=='companion' then social(s,e.npc,'adventure',e.day) end
  elseif e.kind=='flight' then
    if e.reason~='broom' or not bounded(e.amount,100,20000) or not bounded(e.score,15,306) then return false,'invalid flight practice' end
    s.flight.metres=s.flight.metres+e.amount; s.flight.seconds=s.flight.seconds+e.score; s.flight.segments=s.flight.segments+1
    local day=e.day..':flight'
    local bonus=math.max(0,math.min(2,20-(s.career_daily[day] or 0)))
    add(s.career_daily,day,bonus); add(s.career,'flight',bonus)
  elseif e.kind=='food_used' then
    if not validid(e.reason) or not bounded(e.amount,1,100000) then return false,'invalid consumed food' end
    add(s.food_used,e.reason,e.amount)
    add(s.food_daily,e.day,e.amount)
  elseif e.kind=='meal_observed' then
    if e.reason~='small' and e.reason~='large' then return false,'invalid meal size' end
    if not bounded(e.minute,0,1439) then return false,'invalid meal time' end
    local m=e.minute
    local period=(m>=420 and m<540 and 'breakfast') or (m>=720 and m<840 and 'lunch') or (m>=1080 and m<1200 and 'dinner') or 'snack'
    if e.activity~=period then return false,'incorrect meal period' end
    local k=e.day..':'..period
    if (s.meal_periods[k] or 0)>=(period=='snack' and 3 or 1) then return false,'meal period cap' end
    add(s.meal_periods,k,1); s.meals=s.meals+1
  elseif e.kind=='meal' then
    s.meals=s.meals+1
  elseif e.kind=='social' then
    if not validid(e.npc) or not activities[e.activity] then return false,'invalid social action' end
    if not social(s,e.npc,e.activity,e.day) then return false,'daily activity cap' end
  elseif e.kind=='house_points' then
    if not houses[e.house] or not bounded(e.amount,-50,50) or not validid(e.reason) then return false,'invalid points' end
    add(s.points,e.house,e.amount)
  else return false,'unknown event' end
  track_assignment(s,e)
  NPC.track(s,e)
  Contracts.track(s,e)
  Classwork.track(s,e)
  Teacher.track(s,e)
  RepairJobs.track(s,e)
  CareJobs.track(s,e)
  Projects.track(s,e)
  Mastery.track(s,e)
  Wages.track(s,e)
  QuestLinks.track(s,e)
  s.seen[e.id]=true
  return true
end
function M.level(s,subject) return math.floor(math.sqrt((s.xp[subject] or 0)/5))+1 end
function M.career_rank(s,id) return math.floor(math.sqrt((s.career[id] or 0)/10))+1 end
return M
