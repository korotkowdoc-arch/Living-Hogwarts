-- Read-only native object repair observer.
local R={}
function R.new() return {pending={},stack={}} end
function R.reset(r) r.pending={}; r.stack={} end
local function valid(v)
  return v and type(v.key)=='string' and type(v.actor)=='string' and type(v.map)=='string' and type(v.player)=='string' and type(v.wall)=='number' and type(v.day)=='number' and type(v.stamp)=='number'
end
local function same(a,b)
  return valid(a) and valid(b) and a.key==b.key and a.actor==b.actor and a.map==b.map and a.player==b.player and a.day==b.day and b.stamp>=a.stamp and b.stamp-a.stamp<=30 and b.wall>=a.wall and b.wall-a.wall<=60
end
function R.before(r,v,player)
  local frame={key=v and v.key}
  if valid(v) then
    r.pending[v.key]=nil
    for _,x in ipairs(r.stack) do if x.key==v.key then x.invalid=true; frame.invalid=true end end
    if player==true and v.repairable==true and v.broken==true and v.repairing==false then frame.view=v end
  end
  r.stack[#r.stack+1]=frame
end
local function event(v,c,source)
  return {id='repair:'..c.day..':'..v.key,kind='repair',day=c.day,minute=c.minute,reason=v.key,spell='reparo',subject='charms',activity=source and source.job_map}
end
function R.after(r,v,c)
  local f=table.remove(r.stack)
  if not f or f.invalid or not same(f.view,v) or not c or c.day~=v.day then return nil end
  if v.broken==false and v.repairing==false then return event(v,c,f.view) end
  if v.repairing==true then
    local n=0 for _ in pairs(r.pending) do n=n+1 end
    if n<32 then r.pending[v.key]=f.view end
  end
end
function R.complete(r,v,c)
  if not valid(v) then return nil end
  local p=r.pending[v.key]; r.pending[v.key]=nil
  if same(p,v) and c and c.day==v.day and v.broken==false and v.repairing==false then return event(v,c,p) end
end
function R.expire(r,c,wall)
  for key,v in pairs(r.pending) do if not c or c.day~=v.day or c.stamp<v.stamp or c.stamp-v.stamp>30 or wall<v.wall or wall-v.wall>60 then r.pending[key]=nil end end
end
return R
