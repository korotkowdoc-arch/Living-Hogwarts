-- Player-owned sanctuary creatures and verified native harvest state transitions.
local B={}
local function validuid(n) return type(n)=='number' and n==math.floor(n) and n>0 and n<2147483648 end
function B.new() return {pending={}} end
function B.reset(b) b.pending={} end
function B.before(b,st,collector,G,c)
  local v=G.creature_state(st)
  if not v then return end
  b.pending[v.uid]=nil
  if c and G.is_player_id(collector) and v.sanctuary==true and v.ready==true and v.cooldown==false then
    b.pending[v.uid]={stamp=c.stamp,type=v.type}
  end
end
function B.after(b,st,collector,G,c)
  local v=G.creature_state(st)
  if not v then return nil end
  local p=b.pending[v.uid]; b.pending[v.uid]=nil
  if not p or not c or c.stamp~=p.stamp or not G.is_player_id(collector) or v.type~=p.type or v.sanctuary~=true or v.ready~=false or v.cooldown~=true then return nil end
  return {kind='beast_care',subject='beasts',reason='harvest',npc=tostring(v.uid),spell=v.type}
end
function B.effect(target,spell,G)
  if spell~='beastpettingbrush' and spell~='beastfeed' then return nil end
  local v=G.creature_from_actor(target)
  if not v or not validuid(v.uid) or v.sanctuary~=true then return nil end
  return {kind='beast_care',subject='beasts',reason=spell=='beastfeed' and 'feed' or 'brush',npc=tostring(v.uid),spell=v.type}
end
function B.event(e,c)
  e.day=c.day; e.minute=c.minute
  e.id=table.concat({'beast',c.day,e.npc,e.reason},':')
  return e
end
return B
