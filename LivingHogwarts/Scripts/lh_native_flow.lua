-- Only authored native conversation choices can request social actions.
-- No keyboard, synthetic dialogue, or inference from arbitrary story choices.
local N={}
local NPC=require('lh_npc')
local allowed={meeting_plan=true,meeting_cancel=true,field_offer=true,field_cancel=true,wage_claim=true,broom_course=true,broom_cancel=true}
function N.new() return {} end
function N.reset(n) n.pending=nil; n.used={} end
function N.match(cfg,v,raw)
  if type(raw)~='table' or type(v)~='table' or v.active~=true or type(v.asset)~='string' or type(raw.npc)~='string' or type(raw.conversation)~='string' then return nil end
  local bynpc=(cfg.native_dialogue_actions or {})[raw.npc]
  local spec=type(bynpc)=='table' and bynpc[raw.conversation]
  if type(spec)~='table' or spec.asset~=v.asset or type(spec.action)~='string' or spec.action=='' or raw.action~=spec.action or type(raw.total)~='number' or raw.total~=spec.total or raw.total<2 or raw.total>100 or raw.total~=math.floor(raw.total) or type(raw.choice)~='number' or raw.choice~=math.floor(raw.choice) or raw.choice<0 or raw.choice>raw.total then return nil end
  local choice=type(spec.choices)=='table' and spec.choices[raw.choice]
  if type(choice)~='table' or not allowed[choice.kind] or (choice.kind=='meeting_plan' and not NPC.activity_labels[choice.activity]) then return nil end
  if choice.kind=='broom_course' and (type(choice.course)~='string' or not choice.course:match('^[%w_%-]+$')) then return nil end
  return {kind=choice.kind,activity=choice.activity,course=choice.course,npc=raw.npc,asset=v.asset,conversation=raw.conversation}
end
function N.capture(n,c,view,identity,raw,cfg,wall)
  local req=N.match(cfg,view,raw)
  if not req then return false end
  if n.pending or not c or not identity or type(view.actor)~='string' or type(view.map)~='string' then return true end
  if n.day~=c.day then n.day=c.day; n.used={} end
  n.used=n.used or {}
  local key=c.day..':'..raw.npc..':'..raw.conversation..':'..raw.choice
  if n.used[key] then return true end
  n.used[key]=true
  req.day=c.day; req.stamp=c.stamp; req.wall=wall; req.actor=view.actor; req.map=view.map; req.name=identity.name; req.house=identity.house
  n.pending=req
  return true
end
function N.poll(n,c,view,identity,wall)
  local p=n.pending
  if not p then return nil end
  if not c or not view or not identity or identity.name~=p.name or identity.house~=p.house or view.actor~=p.actor or view.map~=p.map or c.day~=p.day or c.stamp<p.stamp or c.stamp-p.stamp>30 or wall<p.wall or wall-p.wall>120 then n.pending=nil; return nil end
  if view.active==true then
    if view.asset~=p.asset then n.pending=nil end
    return nil
  end
  if view.active~=false or view.ready~=true then return nil end
  n.pending=nil
  return p
end
return N
