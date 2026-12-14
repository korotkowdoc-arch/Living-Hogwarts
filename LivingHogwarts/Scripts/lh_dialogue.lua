-- Link an explicitly dispatched, loaded conversation asset to actual gameplay state.
local D={}
local Bonds=require('lh_bonds')
function D.new() return {registered={},attempted={}} end
function D.reset(d) d.pending=nil; d.registered={}; d.attempted={}; d.next_scan=nil end
function D.expose(d,wall,choose,register)
  if d.pending or (d.next_scan and wall<d.next_scan) then return nil end
  d.next_scan=wall+5; d.registered=d.registered or {}; d.attempted=d.attempted or {}
  local v=choose(d.attempted)
  if not v or d.attempted[v.key] then return nil end
  d.attempted[v.key]=true
  if register(v)==true then d.registered[v.key]=true; return 'registered' end
  return 'unconfirmed'
end
-- Choose authored assets by actual context, never generate speech or invent consent.
function D.select(entries,state,c,npc)
  if type(entries)~='table' then return nil end
  if type(entries.path)=='string' then return entries end
  local t=state.meetings[c.day..':'..npc]
  local relation=state.relationships[npc]
  local best,bestpriority
  local ambiguous=false
  for _,entry in ipairs(entries) do
    if type(entry)=='table' and type(entry.path)=='string' and type(entry.id)=='string' then
      local priority=entry.priority or 0
      local trust=entry.min_trust or 0
      local met=entry.meeting_activity==nil or (t and t.status=='planned' and c.minute>=t.start and c.minute<=t.finish and t.activity==entry.meeting_activity)
      if type(priority)=='number' and type(trust)=='number' and (relation and relation.trust or 0)>=trust and met and (entry.graduate==nil or entry.graduate==state.academy.completed) and (entry.interest==nil or entry.interest==(relation and relation.interest==true or false)) and (entry.close_bond~=true or Bonds.ready(relation)) then
        if not bestpriority or priority>bestpriority then best,bestpriority,ambiguous=entry,priority,false
        elseif priority==bestpriority then ambiguous=true end
      end
    end
  end
  if not ambiguous then return best end
end
function D.request(d,c,target,asset,wall,dispatch)
  if d.pending or not c or type(c.stamp)~='number' or type(target)~='string' or target=='' or type(asset)~='table' or type(asset.key)~='string' or asset.key=='' or type(wall)~='number' then return false end
  if dispatch(target,asset)~=true then return false end
  d.pending={npc=target,asset=asset.key,stamp=c.stamp,wall=wall,started=false}
  return true
end
function D.poll(d,c,v,wall)
  local p=d.pending
  if not p then return nil end
  if not c or not v or c.stamp<p.stamp or c.stamp-p.stamp>120 or wall<p.wall or wall-p.wall>300 then D.reset(d); return nil end
  if not p.started and wall-p.wall>10 then D.reset(d); return 'unconfirmed' end
  if v.active==true and v.asset==p.asset then
    if not p.started then p.started=true; return 'started' end
  elseif p.started and v.active==false then D.reset(d); return 'closed'
  elseif v.active==true then D.reset(d); return 'unconfirmed' end
end
return D
