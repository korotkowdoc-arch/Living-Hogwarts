-- Actual population observations, never a synthetic NPC schedule or promise.
local N={}
local Routines=require('lh_routines')
local Timetable=require('lh_timetable')
local function id(v) return type(v)=='string' and #v<=75 and v:match('^[%w_:%-%.]+$')~=nil end
function N.new() return {list={},map=nil,stamp=nil,wall=nil,history={}} end
local function clear_current(n) n.list={}; n.map=nil; n.stamp=nil; n.wall=nil end
function N.reset(n) clear_current(n); n.alert_day=nil; n.alerted={}; n.history={} end
function N.update(n,s,rows)
  clear_current(n)
  if not s or not s.clock or not rows then return end
  n.map=s.map; n.stamp=s.clock.stamp; n.wall=s.wall
  local counts={}
  for _,v in ipairs(rows) do
    if id(v.id) and type(v.distance)=='number' and v.distance>=0 and v.distance<=100 and v.map==s.map then
      counts[v.id]=(counts[v.id] or 0)+1; n.list[v.id]=v
    end
  end
  for k,v in pairs(counts) do if v~=1 then n.list[k]=nil end end
  -- Session-only history, bounded to seven in-game days; one observation
  -- per NPC per half-hour, with no fabricated timetable or extrapolation.
  n.history=n.history or {}
  local day,minute=s.clock.day,s.clock.minute
  if type(day)=='number' and type(minute)=='number' then
    for npc,h in pairs(n.history) do
      for k,entry in pairs(h) do if entry.day>day or day-entry.day>6 then h[k]=nil end end
      if next(h)==nil then n.history[npc]=nil end
    end
    for npc,v in pairs(n.list) do
      if v.station and v.station~='other' and v.transit==false and v.waiting==false then
        local h=n.history[npc] or {}; n.history[npc]=h
        local bucket=math.floor(minute/30)
        h[day..':'..bucket]={day=day,minute=minute,station=v.station,map=s.map}
      end
    end
  end
end
function N.fresh(n,s)
  return s and s.clock and type(s.wall)=='number' and n.map==s.map and n.stamp and s.clock.stamp>=n.stamp and s.clock.stamp-n.stamp<=10 and s.wall>=n.wall and s.wall-n.wall<=15
end
function N.status(v)
  if v.combat==true then return 'в бою' end
  if v.sleeping==true then return 'спит' end
  if v.interacting==true then return 'занят взаимодействием' end
  if v.transit==true then return 'в пути' end
  if v.waiting==true then return 'ожидает место занятия' end
  if v.combat==false and v.sleeping==false and v.interacting==false and v.transit==false and v.waiting==false then return 'нет известных признаков занятости' end
  return 'занятость неизвестна'
end
function N.scan_due(n,s)
  return s and type(s.wall)=='number' and (n.map~=s.map or not n.wall or s.wall<n.wall or s.wall-n.wall>=15)
end
local function outing_stage(activity)
  if activity=='walk' or activity=='adventure' then return 'travel' end
  if activity=='meal' or activity=='study' or activity=='relax' then return 'activity' end
end
function N.accepts(t,activity)
  if not t or t.status~='planned' or t.evidence then return false end
  if t.activity=='outing' then
    local stage=outing_stage(activity)
    return stage~=nil and not ((t.stages or {})[stage])
  end
  return t.activity=='any' or t.activity==activity
end
local function active(t,c)
  return t.day==c.day and t.status=='planned' and not t.evidence and c.minute>=t.start and c.minute<=t.finish
end
-- Only a single eligible planned partner is resolved for the station observer.
function N.station_partner(state,c,kind)
  local activity=({library='study',dining='meal',lounge='relax'})[kind]
  if not activity then return nil end
  local found
  for _,t in pairs(state.meetings) do
    if active(t,c) and N.accepts(t,activity) then
      if found then return nil end
      found=t.npc
    end
  end
  return found
end
function N.has_active_meeting(state,c)
  for _,t in pairs(state.meetings) do if active(t,c) then return true end end
  return false
end
local station_labels={bed='кровать',chair='сиденье',bookshelf='книжный шкаф',dining='обеденное место',other='другая станция'}
function N.available(v)
  return v and v.combat==false and v.sleeping==false and v.interacting==false and v.transit==false and v.waiting==false
end
-- Explicit navigation chooses one active planned partner, or, if none,
-- the nearest available known person. Multiple plans are never guessed.
function N.route_candidate(n,state,s)
  if not N.fresh(n,s) or s.travel~='foot' or s.combat~=false or s.asleep~=false then return nil,'Нет свежих наблюдений' end
  local planned
  for _,t in pairs(state.meetings) do
    if active(t,s.clock) then
      if planned then return nil,'Несколько активных планов встречи' end
      planned=t.npc
    end
  end
  local function eligible(v) return N.available(v) and v.distance>=3 and v.distance<=100 end
  if planned then
    local v=n.list[planned]
    if eligible(v) then return v end
    return nil,'Участник встречи сейчас недоступен или уже рядом'
  end
  local best
  for _,v in pairs(n.list) do
    if eligible(v) and (not best or v.distance<best.distance or (v.distance==best.distance and v.id<best.id)) then best=v end
  end
  if best then return best end
  return nil,'Доступных знакомых поблизости нет'
end
-- Automatic greeting targets only a single active plan, never the nearest stranger.
function N.greeting_candidate(n,state,s,allow)
  if not N.fresh(n,s) or s.travel~='foot' or s.combat~=false or s.asleep~=false then return nil end
  local target
  for _,t in pairs(state.meetings) do
    if active(t,s.clock) then
      if target then return nil end
      target=t.npc
    end
  end
  local v=target and n.list[target]
  if v and allow and allow[target]==true and N.available(v) and v.distance<=3 then return target end
end
function N.history_lines(n,id)
  local rows={}
  for _,v in pairs((n.history or {})[id] or {}) do rows[#rows+1]=v end
  table.sort(rows,function(a,b) if a.day~=b.day then return a.day>b.day end return a.minute>b.minute end)
  local out={}
  for i=1,math.min(3,#rows) do
    local v=rows[i]
    out[#out+1]=string.format('  Наблюдался: день %d, %02d:%02d · %s',v.day,math.floor(v.minute/60),v.minute%60,station_labels[v.station] or v.station)
  end
  return out
end
function N.alerts(n,state,s,cfg)
  local out={}
  if not N.fresh(n,s) then return out end
  if n.alert_day~=s.clock.day then n.alert_day=s.clock.day; n.alerted={} end
  for _,t in pairs(state.meetings) do
    local v=n.list[t.npc]
    if active(t,s.clock) and not n.alerted[t.npc] and v and v.distance<=20 then
      n.alerted[t.npc]=true
      out[#out+1]='Личный план встречи: '..((cfg.npc_labels or {})[t.npc] or t.npc)..' в '..math.floor(v.distance)..' м; '..N.status(v)..'.'
    end
  end
  table.sort(out)
  return out
end
function N.lines(n,s,cfg)
  if not N.fresh(n,s) then return {'Свежих наблюдений нет.'} end
  local a={}
  for _,v in pairs(n.list) do a[#a+1]=v end
  table.sort(a,function(a,b) if a.distance==b.distance then return a.id<b.id end return a.distance<b.distance end)
  local lines={}
  for i=1,math.min(8,#a) do
    local v=a[i]
    lines[#lines+1]=((cfg.npc_labels or {})[v.id] or v.id)..' · '..math.floor(v.distance)..' м'
    lines[#lines+1]='  '..N.status(v)
    if station_labels[v.station] then lines[#lines+1]='  Текущая станция: '..station_labels[v.station] end
    if station_labels[v.goal_station] and not v.station then lines[#lines+1]='  Назначенная станция: '..station_labels[v.goal_station] end
    if i<=3 then
      for _,line in ipairs(N.history_lines(n,v.id)) do lines[#lines+1]=line end
    end
  end
  if #lines==0 then lines[1]='Знакомые персонажи поблизости не обнаружены.' end
  return lines
end
N.activities={'any','talk','walk','study','meal','relax','adventure','outing'}
N.activity_labels={any='любое совместное занятие',talk='беседа',walk='прогулка',study='совместная учёба',meal='время за столом',relax='совместный отдых',adventure='путешествие',outing='совместная прогулка и занятие'}
function N.next_activity(activity)
  for i,v in ipairs(N.activities) do if v==activity then return N.activities[i%#N.activities+1] end end
  return 'any'
end
-- Avoid simultaneous player meetings. Preserve the replay semantics of old events.
local function free_window(state,c,start,duration)
  local last=math.min(1439-duration,c.minute+240)
  while start<=last do
    local after=start
    for _,t in pairs(state.meetings or {}) do
      if t.day==c.day and t.status=='planned' and start<t.finish+10 and start+duration+10>t.start then
        after=math.max(after,t.finish+10)
      end
    end
    for _,l in ipairs(Timetable.for_day(c.day,state)) do
      if start<l[2]+10 and start+duration+10>l[1] then after=math.max(after,l[2]+10) end
    end
    if after==start then return start end
    start=after
  end
end
function N.plan(state,c,npc,activity,learn)
  activity=activity or 'any'
  if not N.activity_labels[activity] then return nil end
  if not id(npc) or not state.relationships[npc] then return nil end
  local learned=learn and Routines.recommend(state,c,npc,activity)
  local start=learned and learned.start or c.minute+15
  local duration=activity=='outing' and 180 or 60
  if start+duration>=1440 then return nil end
  local key=c.day..':'..npc
  if state.meetings[key] then return nil end
  local available=free_window(state,c,start,duration)
  if not available then return nil end
  if available~=start then
    return {id='meet_plan:'..key,kind='meet_plan_window',day=c.day,minute=c.minute,npc=npc,score=available,amount=available+duration,activity=activity,reason=learned and learned.station or 'fallback'}
  end
  return {id='meet_plan:'..key,kind=learned and 'meet_plan_routine' or 'meet_plan',day=c.day,minute=c.minute,npc=npc,score=start,amount=start+duration,activity=activity,reason=learned and learned.station or nil}
end
function N.cancel(state,c,npc)
  local t=id(npc) and state.meetings[c.day..':'..npc]
  if not t or t.status~='planned' or t.evidence or c.minute>t.finish then return nil end
  return {id='meet_cancel:'..c.day..':'..npc,kind='meet_cancel',day=c.day,minute=c.minute,npc=npc}
end
function N.apply(state,e)
  if not id(e.npc) then return false,'invalid meeting npc' end
  local key=e.day..':'..e.npc
  if e.kind=='meet_plan' or e.kind=='meet_plan_routine' or e.kind=='meet_plan_window' then
    local duration=e.activity=='outing' and 180 or 60
    if not N.activity_labels[e.activity or 'any'] or not state.relationships[e.npc] or state.meetings[key] or type(e.minute)~='number' or e.minute~=math.floor(e.minute) or e.minute<0 or e.minute>=1440 then return false,'invalid meeting plan' end
    local expected=e.minute+15; local learned
    if e.kind=='meet_plan_routine' or e.kind=='meet_plan_window' and e.reason~='fallback' then
      learned=Routines.recommend(state,{day=e.day,minute=e.minute},e.npc,e.activity or 'any')
      if not learned or learned.station~=e.reason then return false,'missing routine evidence' end
      expected=learned.start
    end
    if e.kind=='meet_plan_window' then
      local available=free_window(state,{day=e.day,minute=e.minute},expected,duration)
      if not available or available==expected then return false,'missing schedule conflict' end
      expected=available
    end
    if e.score~=expected or e.amount~=expected+duration or e.amount>=1440 then return false,'invalid meeting time' end
    state.meetings[key]={npc=e.npc,day=e.day,start=e.score,finish=e.amount,status='planned',activity=e.activity or 'any',learned=learned and learned.days or nil,shifted=e.kind=='meet_plan_window' or nil}
  elseif e.kind=='meet_cancel' then
    local t=state.meetings[key]
    if not t or t.status~='planned' or t.evidence or e.id~='meet_cancel:'..key or type(e.minute)~='number' or e.minute~=math.floor(e.minute) or e.minute<0 or e.minute>t.finish then return false,'meeting cannot be cancelled' end
    t.status='cancelled'
  elseif e.kind=='meet_done' then
    local t=state.meetings[key]
    if not t or t.status~='planned' or type(e.minute)~='number' or e.minute<t.start or e.minute>=1440 or not t.evidence_by_id or not t.evidence_by_id[e.reason] or e.minute<t.evidence_by_id[e.reason].minute then return false,'no matching meeting evidence' end
    if t.activity=='outing' and (not t.stages or not t.stages.travel or not t.stages.activity or e.reason~=t.evidence) then return false,'outing requires both stages' end
    t.status='done'
  else return false,'unknown meeting' end
  return true
end
function N.track(state,e)
  local shared={study=true,meal=true,walk=true,adventure=true,relax=true}
  if not (e.kind=='dialogue' or ((e.kind=='social' or e.kind=='station_meeting') and shared[e.activity]) or (e.kind=='field_done' and e.activity=='companion')) or not id(e.npc) or type(e.minute)~='number' then return end
  local t=state.meetings[e.day..':'..e.npc]
  local activity=e.kind=='dialogue' and 'talk' or e.kind=='field_done' and 'adventure' or e.activity
  -- Preserve the replay behavior of pre-outing ordinary plans.
  local accepts=t and t.status=='planned' and ((t.activity=='outing' and N.accepts(t,activity)) or (t.activity~='outing' and (t.activity=='any' or t.activity==activity)))
  if accepts and e.minute>=t.start and e.minute<=t.finish then
    t.evidence_by_id=t.evidence_by_id or {}
    t.evidence_by_id[e.id]={minute=e.minute,kind=e.kind}
    if t.activity=='outing' then
      t.stages=t.stages or {}
      t.stages[outing_stage(activity)]=e.id
      if t.stages.travel and t.stages.activity then t.evidence=e.id end
    else t.evidence=e.id end
  end
end
function N.completions(state,c)
  local out={}
  for _,t in pairs(state.meetings) do
    if t.day==c.day and t.status=='planned' and t.evidence and t.evidence_by_id then
      local proof=t.evidence_by_id[t.evidence]
      if proof and c.minute>=proof.minute then
        out[#out+1]={id='meet_done:'..t.day..':'..t.npc,kind='meet_done',day=c.day,minute=c.minute,npc=t.npc,reason=t.evidence}
      end
    end
  end
  return out
end
function N.meetings(state,c,cfg)
  local out={}
  for _,t in pairs(state.meetings) do
    if t.day==c.day then
      local function tm(m) return string.format('%02d:%02d',math.floor(m/60),m%60) end
      local line=((cfg.npc_labels or {})[t.npc] or t.npc)..' '..tm(t.start)..'–'..tm(t.finish)..' · '..N.activity_labels[t.activity or 'any']..' · '..(t.status=='done' and 'состоялась' or t.status=='cancelled' and 'отменена' or c.minute>t.finish and 'время истекло' or 'личный план')
      if t.shifted then line=line..' | свободное окно календаря' elseif t.learned then line=line..' | по '..t.learned..' дням наблюдений' end
      if t.activity=='outing' then
        local stages=t.stages or {}
        line=line..'\n  Прогулка или путешествие: '..(stages.travel and 'да' or 'нет')..' | Учёба, трапеза или отдых: '..(stages.activity and 'да' or 'нет')
      end
      out[#out+1]=line
    end
  end
  table.sort(out)
  if #out==0 then out[1]='Нет запланированных встреч.' end
  return out
end
return N
