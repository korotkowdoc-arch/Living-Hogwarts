-- One native cooldown adjustment per verified cast. Explicit mapping is
-- required because spell type and cooldown key are not necessarily identical.
local M={}
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<1000000 end
local function valid(v)
  return v and type(v.actor)=='string' and type(v.profile)=='string' and type(v.tool)=='string' and type(v.raw)=='string'
end
local function same(a,b)
  return valid(a) and valid(b) and a.actor==b.actor and a.profile==b.profile and a.tool==b.tool and a.raw==b.raw
end
function M.new() return {casts={},blocked={}} end
function M.reset(s) s.casts={}; s.blocked={} end
function M.start(s,spell,v,c,wall,rank)
  if not valid(v) or not c or not finite(wall) then return end
  -- Another Start for the same object replaces the prior token only after
  -- the prior cast window. Multi-target effects never create new tokens.
  local old=s.casts[spell]
  if old and same(old.view,v) and wall>=old.wall and wall-old.wall<2 then return end
  s.casts[spell]={view=v,stamp=c.stamp,wall=wall,rank=rank or 0}
end
function M.plan(s,spell,v,c,wall,entry)
  local p=s.casts[spell]
  if not p or p.used or s.blocked[spell] or not same(p.view,v) or not c or not finite(wall) or wall<p.wall or wall-p.wall>10 or c.stamp<p.stamp or c.stamp-p.stamp>5 then return nil end
  p.used=true
  if p.rank<1 or p.rank>3 or type(entry)~='table' or entry.raw~=v.raw or type(entry.cooldown_name)~='string' or not entry.cooldown_name:match('^[%w_]+$') or not finite(entry.seconds_per_rank) or math.abs(entry.seconds_per_rank)<0.05 or math.abs(entry.seconds_per_rank)>0.5 or (entry.improvement~='increase' and entry.improvement~='decrease') then return nil end
  if spell=='avada_kedavra' or spell=='crucio' or spell=='imperio' then return nil end
  return {view=v,name=entry.cooldown_name,seconds=entry.seconds_per_rank*p.rank,improvement=entry.improvement,spell=spell}
end
function M.result(s,req,before,after,attempted)
  if not attempted then return false end
  if not finite(before) or not finite(after) or before<0 or before>1 or after<0 or after>1 then s.blocked[req.spell]=true; return false end
  local delta=after-before
  if (req.improvement=='increase' and delta>0.0001) or (req.improvement=='decrease' and delta< -0.0001) then return true end
  s.blocked[req.spell]=true
  return false
end
return M
