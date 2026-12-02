-- Consequences of authored, observed dialogue choices. Player intent is not NPC consent.
local B={}
B.effects={kindness={2,1},insult={-4,-2},apology={1,0},interest={0,0},withdraw={0,0}}
function B.history(r)
  local days,kinds={},{}
  local n,k=0,0
  for _,v in ipairs(r and r.memory or {}) do
    if v.activity=='walk' or v.activity=='study' or v.activity=='meal' or v.activity=='relax' or v.activity=='adventure' then
      if not days[v.day] then days[v.day]=true; n=n+1 end
      if not kinds[v.activity] then kinds[v.activity]=true; k=k+1 end
    end
  end
  return n,k
end
function B.ready(r)
  local n,k=B.history(r)
  return r~=nil and r.trust>=25 and n>=3 and k>=3
end
function B.event(cfg,state,e)
  if not e or e.kind~='dialogue' or not state.dialogue_events[e.id] then return nil end
  local npc=type(cfg.dialogue_effects)=='table' and cfg.dialogue_effects[e.npc]
  local conversation=type(npc)=='table' and npc[e.reason]
  local effect=type(conversation)=='table' and conversation.total==e.amount and type(conversation.choices)=='table' and conversation.choices[e.score]
  if not B.effects[effect] then return nil end
  if effect=='interest' and not B.ready(state.relationships[e.npc]) then return nil end
  return {id='bond:'..e.id,kind='dialogue_effect',day=e.day,minute=e.minute,npc=e.npc,reason=e.id,activity=effect}
end
function B.apply(s,e)
  local proof=s.dialogue_events[e.reason]
  local r=s.relationships[e.npc]
  local effect=B.effects[e.activity]
  if not proof or not r or not effect or proof.npc~=e.npc or proof.day~=e.day or proof.minute~=e.minute or s.dialogue_effects[e.reason] then return false,'invalid dialogue evidence' end
  local daily=e.day..':dialogue:'..e.activity
  if r.last[daily] then return false,'daily dialogue effect cap' end
  if e.activity=='interest' and (r.interest or not B.ready(r)) then return false,'interest prerequisites' end
  if e.activity=='withdraw' and not r.interest then return false,'no declared interest' end
  if e.activity=='interest' then r.interest=true
  elseif e.activity=='withdraw' then r.interest=false end
  r.trust=math.max(-100,math.min(100,r.trust+effect[1]))
  r.affection=math.max(-100,math.min(100,r.affection+effect[2]))
  r.last[daily]=true
  r.memory[#r.memory+1]={day=e.day,activity=e.activity,conversation=proof.conversation,choice=proof.score}
  if #r.memory>30 then table.remove(r.memory,1) end
  s.dialogue_effects[e.reason]=true
  return true
end
return B
