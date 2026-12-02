-- Link an explicitly dispatched, loaded conversation asset to actual gameplay state.
local D={}
function D.new() return {} end
function D.reset(d) d.pending=nil end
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
