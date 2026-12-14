-- Connect an explicitly accepted personal plan to the native systemic companion
-- manager. Opt-in only, no spawning, quest companions or inferred consent.
local A={}
local eligible={walk=true,outing=true,adventure=true,study=true}
function A.new() return {attempted={},deferred={}} end
function A.reset(a) a.attempted={}; a.deferred={}; a.day=nil; a.auto=nil end
function A.manual(a) a.auto=nil end
local function active(t,c)
  return t and t.day==c.day and t.status=='planned' and not t.evidence and c.minute>=t.start and c.minute<=t.finish and eligible[t.activity]==true
end
function A.candidate(state,c,rows,allow)
  local t
  for _,v in pairs(state.meetings) do
    if v.day==c.day and v.status=='planned' and not v.evidence and c.minute>=v.start and c.minute<=v.finish then
      if t then return nil end
      t=v
    end
  end
  if not active(t,c) or not allow or allow[t.npc]~=true then return nil end
  local found
  for _,v in pairs(rows or {}) do
    if v.id==t.npc then
      if found then return nil end
      found=v
    end
  end
  if not found or type(found.distance)~='number' or found.distance~=found.distance or found.distance>3 or found.distance<0 or found.combat~=false or found.sleeping~=false or found.interacting~=false or found.transit~=false or found.waiting~=false then return nil end
  return t
end
-- step returns a request, never alters companion state by itself.
function A.step(a,state,c,companion,rows,allow,wall,enabled)
  if a.day~=c.day then a.day=c.day; a.attempted={}; a.deferred={} end
  local auto=a.auto
  if auto then
    if companion.pending then return nil end
    if not companion.owned or companion.owned.id~=auto.npc then a.auto=nil; return nil end
    local t=state.meetings[auto.day..':'..auto.npc]
    if enabled and active(t,c) then return nil end
    local field=state.field_trip
    if field and field.day==c.day and field.status=='active' and field.npc==auto.npc then return nil end
    if auto.tries>=3 or (auto.wall and (wall<auto.wall or wall-auto.wall<30)) then return nil end
    return {action='leave',npc=auto.npc}
  end
  if not enabled or companion.pending or companion.owned then return nil end
  local t=A.candidate(state,c,rows,allow)
  if not t then return nil end
  local key=t.day..':'..t.npc
  if a.attempted[key] or (a.deferred[key] and wall<a.deferred[key]) then return nil end
  return {action='join',npc=t.npc,day=t.day,key=key}
end
function A.defer(a,req,wall)
  if req.action=='join' then a.deferred[req.key]=wall+30
  elseif req.action=='leave' and a.auto then a.auto.wall=wall end
end
function A.result(a,req,accepted,wall)
  if req.action=='join' then
    a.attempted[req.key]=true
    if accepted then a.auto={npc=req.npc,day=req.day,tries=0} end
  elseif req.action=='leave' and a.auto then
    a.auto.tries=a.auto.tries+1; a.auto.wall=wall
  end
end
return A
