-- Local, opt-in student activities. No scheduling overrides, teleports,
-- forced companion commands or retries after an ambiguous native request.
local A={}
local kinds={study='library',meal='dining',relax='lounge'}
local function id(v) return type(v)=='string' and #v<=65 and v:match('^[%w_:%-%.]+$')~=nil end
local function int(v,a,b) return type(v)=='number' and v==math.floor(v) and v>=a and v<=b end
function A.window(c,cfg)
  if not c or type(c.minute)~='number' then return nil end
  local actions=cfg.npc_auto_station_actions or {}
  for _,w in ipairs(cfg.npc_leisure_windows or {}) do
    if type(w)=='table' and int(w[1],0,1439) and int(w[2],w[1]+10,1439) and c.minute>=w[1] and c.minute<w[2]-5 then
      local activity=w[3] or 'relax'
      if kinds[activity] and int(actions[activity],1,1000) then return {start=w[1],finish=w[2],activity=activity} end
    end
  end
end
function A.new() return {attempted={},deferred={},day=nil,wall=nil,pending=nil} end
function A.reset(a) a.attempted={}; a.deferred={}; a.day=nil; a.wall=nil; a.pending=nil end
local function safe(v)
  return v and v.clock and v.travel=='foot' and v.asleep==false and v.combat==false and type(v.actor)=='string' and type(v.map)=='string' and type(v.wall)=='number'
end
local function entry(e)
  return type(e)=='table' and id(e.id) and id(e.npc) and kinds[e.activity] and type(e.station)=='string' and #e.station>0 and #e.station<=512 and int(e.start,0,1439) and int(e.finish,e.start+10,1439) and int(e.action,1,1000) and int(e.connection,0,30) and int(e.duration,10,30) and int(e.speed,0,300) and (e.player_station==nil or (type(e.player_station)=='string' and #e.player_station>0 and #e.player_station<=512))
end
function A.due(a,v)
  return safe(v) and not a.pending and (not a.wall or v.wall>=a.wall and v.wall-a.wall>=15)
end
-- Reserve the leisure part of a plan for actual station activity, rather
-- than auto-assigning the same NPC as a follower at the same time.
local function active_plan(s,c)
  local t
  for _,v in pairs(s.meetings or {}) do
    if v.day==c.day and v.status=='planned' and not v.evidence and c.minute>=v.start and c.minute<=v.finish then
      if t then return nil end; t=v
    end
  end
  return t
end
function A.leisure_plan(s,c,allow)
  local t=active_plan(s,c)
  if not t or not allow or allow[t.npc]~=true or (s.npc_tasks or {})[c.day..':'..t.npc] or c.minute>=t.finish-5 then return nil end
  if t.activity=='relax' or (t.activity=='outing' and (t.stages or {}).travel and not (t.stages or {}).activity) then return t end
end
function A.auto_plan(s,c,allow,actions,kind)
  local t=active_plan(s,c)
  if not t or not allow or allow[t.npc]~=true or (s.npc_tasks or {})[c.day..':'..t.npc] or c.minute>=t.finish-5 or type(actions)~='table' then return nil end
  local activity
  if t.activity=='outing' then
    if not (t.stages or {}).travel or (t.stages or {}).activity then return nil end
    for _,a in ipairs({'relax','study','meal'}) do
      if int(actions[a],1,1000) and (not kind or kinds[a]==kind) then activity=a; break end
    end
  elseif kinds[t.activity] and int(actions[t.activity],1,1000) and (not kind or kinds[t.activity]==kind) then activity=t.activity end
  if activity then return {npc=t.npc,start=t.start,finish=t.finish,activity=activity} end
end
function A.holds_meeting(s,c,entries,allow,auto_leisure)
  local t=active_plan(s,c)
  if not t or not allow or allow[t.npc]~=true or (s.npc_tasks or {})[c.day..':'..t.npc] then return false end
  local total=0; for k in pairs(s.npc_tasks or {}) do if k:match('^'..c.day..':') then total=total+1 end end
  if total>=4 then return false end
  if type(auto_leisure)=='table' and A.auto_plan(s,c,allow,auto_leisure) then return true end
  if auto_leisure==true and A.leisure_plan(s,c,allow) then return true end
  if t.activity=='outing' and not (t.stages or {}).travel then return false end
  for _,e in ipairs(entries or {}) do
    if entry(e) and e.player_station and e.npc==t.npc and c.minute>=e.start and c.minute<e.finish-5 and (t.activity==e.activity or t.activity=='any' or t.activity=='outing' and not (t.stages or {}).activity) then return true end
  end
  return false
end
function A.select(a,s,v,entries,allow)
  if not safe(v) or a.pending then return nil end
  local c=v.clock
  if a.day~=c.day then a.day=c.day; a.attempted={}; a.deferred={} end
  if a.wall and (v.wall<a.wall or v.wall-a.wall<15) then return nil end
  a.wall=v.wall
  local total=0
  for k in pairs(s.npc_tasks or {}) do if k:match('^'..c.day..':') then total=total+1 end end
  if total>=4 then return nil end
  local active
  for _,t in pairs(s.meetings or {}) do
    if t.day==c.day and t.status=='planned' and not t.evidence and c.minute>=t.start and c.minute<=t.finish then
      if active then return nil end; active=t
    end
  end
  local chosen
  for _,e in ipairs(entries or {}) do
    if entry(e) and allow and allow[e.npc]==true and c.minute>=e.start and c.minute<e.finish-5 and not a.attempted[e.id] and (not a.deferred[e.id] or v.wall>=a.deferred[e.id]) and not (s.npc_tasks or {})[c.day..':'..e.npc] then
      local meet=e.player_station~=nil
      local suitable=not active and not meet or active and meet and (active.activity~='outing' or (active.stages or {}).travel) and active.npc==e.npc and (active.activity==e.activity or active.activity=='any' or active.activity=='outing' and not (active.stages or {}).activity) and v.station and v.station.key==e.player_station and v.station.kind==kinds[e.activity]
      if suitable and (not chosen or (chosen.auto==true and e.auto~=true) or ((chosen.auto==true)==(e.auto==true) and e.id<chosen.id)) then chosen=e end
    end
  end
  return chosen
end
function A.defer(a,e,wall) a.deferred[e.id]=wall+60 end
function A.intent(e,v)
  if not entry(e) or not safe(v) then return nil end
  return {id='npc_task:'..v.clock.day..':'..e.npc,kind='npc_task',day=v.clock.day,minute=v.clock.minute,npc=e.npc,activity=e.activity,reason=e.id}
end
function A.apply(s,e)
  if not id(e.npc) or not id(e.reason) or not kinds[e.activity] or not int(e.minute,0,1439) then return false,'invalid npc task' end
  local k=e.day..':'..e.npc
  if e.kind=='npc_task' then
    local total=0; for id in pairs(s.npc_tasks) do if id:match('^'..e.day..':') then total=total+1 end end
    if e.id~='npc_task:'..k or s.npc_tasks[k] or total>=4 then return false,'npc task already attempted or daily cap' end
    s.npc_tasks[k]={id=e.reason,activity=e.activity,minute=e.minute,status='requested'}
  elseif e.kind=='npc_task_seen' then
    local t=s.npc_tasks[k]
    if e.id~='npc_task_seen:'..k or not t or t.status~='requested' or t.id~=e.reason or t.activity~=e.activity or e.minute<t.minute or e.minute-t.minute>60 then return false,'invalid native station confirmation' end
    t.status='observed'
  else return false,'unknown npc task event' end
  return true
end
function A.result(a,e,v,target,accepted)
  a.attempted[e.id]=true
  a.pending={entry=e,actor=v.actor,map=v.map,day=v.clock.day,minute=v.clock.minute,wall=v.wall,target=target,confirmed=false,accepted=accepted==true}
end
function A.poll(a,v,view)
  local p=a.pending
  if not p then return nil end
  if not safe(v) or v.actor~=p.actor or v.map~=p.map or v.clock.day~=p.day or v.clock.minute<p.minute or v.clock.minute-p.minute>60 or v.wall<p.wall or v.wall-p.wall>120 then a.pending=nil; return nil end
  if not view or view.actor~=p.target.actor or view.entity~=p.target.entity or view.map~=p.map then a.pending=nil; return nil end
  if p.accepted and view.key==p.target.key and view.transit==false and view.waiting==false then
    if not p.confirmed then
      local e=p.entry
      return {id='npc_task_seen:'..p.day..':'..e.npc,kind='npc_task_seen',day=p.day,minute=v.clock.minute,npc=e.npc,activity=e.activity,reason=e.id}
    end
  elseif p.confirmed then a.pending=nil end
end
function A.confirm(a,e,committed)
  local p=a.pending
  if not p or not e or e.kind~='npc_task_seen' or e.npc~=p.entry.npc or e.reason~=p.entry.id or e.day~=p.day then return false end
  if committed==true then p.confirmed=true; return true end
  a.pending=nil; return false
end
function A.partner(a,v,npc)
  local p=a.pending
  if p and p.confirmed and p.entry.player_station and p.entry.npc==npc and safe(v) and v.actor==p.actor and v.map==p.map and v.station and v.station.key==p.entry.player_station and v.station.kind==kinds[p.entry.activity] then return p.target.key end
end
return A
