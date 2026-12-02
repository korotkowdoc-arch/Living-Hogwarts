-- Track actual event completion near the player. Presence is not authorship of the event.
local W={}
local function valid(v) return v and type(v.id)=='string' and #v.id<=60 and type(v.actor)=='string' and type(v.player)=='string' and type(v.map)=='string' end
function W.new() return {} end
function W.reset(w) w.pending=nil end
function W.before(w,v,c)
  w.pending=nil
  if valid(v) and c then w.pending={v=v,stamp=c.stamp} end
end
function W.after(w,v,c)
  local p=w.pending; w.pending=nil
  if not p or not valid(v) or not c or c.stamp~=p.stamp then return nil end
  local a=p.v
  if a.id~=v.id or a.actor~=v.actor or a.player~=v.player or a.map~=v.map then return nil end
  return {id='world_seen:'..c.day..':'..v.id,kind='world_seen',day=c.day,minute=c.minute,reason=v.id}
end
return W
