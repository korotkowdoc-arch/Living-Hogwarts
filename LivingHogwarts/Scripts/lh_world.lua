-- Track actual event completion near the player. Presence is not authorship of the event.
local W={}
local function valid(v) return v and type(v.id)=='string' and #v.id<=60 and type(v.actor)=='string' and type(v.player)=='string' and type(v.map)=='string' end
function W.new() return {stack={}} end
function W.reset(w) w.stack={} end
function W.before(w,v,c)
  local stack=w.stack
  if #stack>0 then
    -- Reentrant events are ambiguous: never attribute the inner or outer completion.
    for _,p in ipairs(stack) do p.ambiguous=true end
  end
  stack[#stack+1]={v=valid(v) and v or nil,stamp=c and c.stamp,ambiguous=#stack>0}
end
function W.after(w,v,c)
  local p=table.remove(w.stack)
  if p and (p.ambiguous or not p.v) then return nil end
  if not p or not valid(v) or not c or c.stamp~=p.stamp then return nil end
  local a=p.v
  if a.id~=v.id or a.actor~=v.actor or a.player~=v.player or a.map~=v.map then return nil end
  return {id='world_seen:'..c.day..':'..v.id,kind='world_seen',day=c.day,minute=c.minute,reason=v.id}
end
return W
