-- Local restoration jobs use only actual broken, repairable native objects.
-- A normal player-cast Reparo must trigger the existing repair observer.
local R={}
local function id(v) return type(v)=='string' and #v<=65 and v:match('^[%w_:%-%.]+$')~=nil end
local function int(v,a,b) return type(v)=='number' and v==math.floor(v) and v>=a and v<=b end
function R.choose(s,c,rows)
  local existing=s.repair_jobs[c.day]
  if existing then return nil end
  local counts={}
  for _,v in ipairs(rows or {}) do if id(v.key) then counts[v.key]=(counts[v.key] or 0)+1 end end
  local best
  for _,v in ipairs(rows or {}) do
    if id(v.key) and counts[v.key]==1 and id(v.map_key) and v.broken==true and v.repairable==true and v.repairing==false and type(v.distance)=='number' and v.distance>=3 and v.distance<=30 and not s.repair_daily[c.day..':'..v.key] and (not best or v.distance<best.distance or v.distance==best.distance and v.key<best.key) then best=v end
  end
  if not best then return nil end
  return {id='repair_job:'..c.day,kind='repair_job',day=c.day,minute=c.minute,reason=best.key,activity=best.map_key},best
end
function R.hint(job,rows)
  local found
  for _,v in ipairs(rows or {}) do
    if v.key==job.target and v.map_key==job.map and v.broken==true and v.repairable==true and v.repairing==false then
      if found then return nil end; found=v
    end
  end
  if found and type(found.distance)=='number' and type(found.angle)=='number' then
    local a=found.angle; local side=math.abs(a)<20 and 'прямо' or a>0 and ('правее '..math.floor(a)..'°') or ('левее '..math.floor(-a)..'°')
    return 'Повреждённый предмет: '..math.floor(found.distance)..' м, '..side
  end
end
function R.complete(s,e)
  local t=s.repair_jobs[e.day]
  if e.kind~='repair' or not t or t.status~='open' or t.target~=e.reason or e.minute<t.minute then return nil end
  return {id='repair_job_done:'..e.day,kind='repair_job_done',day=e.day,minute=e.minute,reason=t.target,activity=t.map,spell=e.id}
end
function R.track(s,e)
  s.repair_job_source=e.kind=='repair' and {id=e.id,target=e.reason,day=e.day,minute=e.minute} or nil
end
function R.apply(s,e)
  if not id(e.reason) or not id(e.activity) or not int(e.minute,0,1439) then return false,'invalid restoration job' end
  local t=s.repair_jobs[e.day]
  if e.kind=='repair_job' then
    if e.id~='repair_job:'..e.day or t or s.repair_daily[e.day..':'..e.reason] then return false,'restoration job already offered or repaired' end
    s.repair_jobs[e.day]={target=e.reason,map=e.activity,minute=e.minute,status='open'}
  elseif e.kind=='repair_job_done' then
    local source=s.repair_job_source
    if e.id~='repair_job_done:'..e.day or not t or t.status~='open' or t.target~=e.reason or t.map~=e.activity or not source or source.id~=e.spell or source.target~=t.target or source.day~=e.day or source.minute~=e.minute or e.minute<t.minute then return false,'missing actual repair result' end
    t.status='done'
    s.career.artificer=(s.career.artificer or 0)+3
  else return false,'unknown restoration job' end
  return true
end
return R
