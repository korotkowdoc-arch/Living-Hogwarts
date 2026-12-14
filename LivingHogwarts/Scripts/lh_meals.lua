-- Native Able ability observations: ownership, start, end, interrupt and elapsed animation time.
local M={}
function M.new() return {active={}} end
function M.reset(s) s.active={} end
local function valid(v)
  return v and type(v.id)=='string' and v.id~='' and type(v.length)=='number' and v.length==v.length and v.length>=0.2 and v.length<=120
end
function M.start(s,name,v,c,wall)
  if not valid(v) or not c or (name~='small' and name~='large') then return end
  s.active[name]={id=v.id,length=v.length,stamp=c.stamp,wall=wall}
end
function M.interrupt(s,name,v)
  local p=s.active[name]
  if p and (not v or v.id==p.id) then s.active[name]=nil end
end
function M.finish(s,name,v,c,wall)
  local p=s.active[name]; s.active[name]=nil
  if not p or not valid(v) or not c or p.id~=v.id or math.abs(p.length-v.length)>0.01 then return nil end
  if c.stamp<p.stamp or c.stamp-p.stamp>5 or wall<p.wall or wall-p.wall>150 then return nil end
  if type(v.ratio)~='number' or v.ratio~=v.ratio or v.ratio<0.90 or v.ratio>1.10 then return nil end
  if wall-p.wall<math.max(0,math.floor(p.length*0.25)) then return nil end
  return {kind='meal_observed',reason=name,day=c.day,minute=c.minute}
end
function M.period(c)
  if c.minute>=420 and c.minute<540 then return 'breakfast'
  elseif c.minute>=720 and c.minute<840 then return 'lunch'
  elseif c.minute>=1080 and c.minute<1200 then return 'dinner' end
  return 'snack'
end
return M
