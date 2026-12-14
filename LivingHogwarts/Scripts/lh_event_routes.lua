-- Track actual engine load/end callbacks, never force or complete world events.
local E={}
function E.new() return {active={}} end
function E.reset(s) s.active={} end
local function good(v)
  return v and type(v.id)=='string' and #v.id<=60 and type(v.actor)=='string' and type(v.map)=='string' and type(v.player)=='string'
end
function E.loaded(s,v,c)
  if not good(v) or not c or type(c.stamp)~='number' then return end
  -- One live actor per location; ambiguity removes the offer.
  local old=s.active[v.id]
  if not old then local count=0; for _ in pairs(s.active) do count=count+1 end; if count>=64 then return end end
  if old and old.actor~=v.actor then s.active[v.id]={ambiguous=true,stamp=c.stamp}; return end
  if old and old.ambiguous then return end
  s.active[v.id]={actor=v.actor,map=v.map,player=v.player,id=v.id,stamp=c.stamp}
end
function E.ended(s,v)
  if v and type(v.id)=='string' and type(v.actor)=='string' then
    local old=s.active[v.id]
    if old and old.actor==v.actor then s.active[v.id]=nil end
  end
end
function E.prune(s,c,snap)
  for id,v in pairs(s.active) do
    if not c or not snap or c.stamp<v.stamp or c.stamp-v.stamp>180 or (not v.ambiguous and (snap.map~=v.map or snap.actor~=v.player)) then s.active[id]=nil end
  end
end
function E.choose(s,c,snap,rows)
  E.prune(s,c,snap)
  if not snap or snap.travel~='foot' or snap.combat~=false or snap.asleep~=false then return nil end
  local counts={}
  for _,v in ipairs(rows or {}) do if good(v) then counts[v.id]=(counts[v.id] or 0)+1 end end
  local best
  for _,v in ipairs(rows or {}) do
    local old=good(v) and s.active[v.id]
    if old and not old.ambiguous and counts[v.id]==1 and old.actor==v.actor and old.map==v.map and old.player==v.player and v.map==snap.map and v.player==snap.actor and type(v.distance)=='number' and v.distance>=5 and v.distance<=200 and (not best or v.distance<best.distance or (v.distance==best.distance and v.id<best.id)) then best=v end
  end
  return best
end
return E
