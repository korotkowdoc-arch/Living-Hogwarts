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
function R.current(s,c)
  local initial=s.repair_jobs[c.day]
  if initial and initial.status=='open' then return initial end
  local day=(s.repair_routes or {})[c.day]
  if day and day.current and day.current.status=='open' then return day.current end
end
function R.choose_next(s,c,rows)
  local initial=s.repair_jobs[c.day]
  if not initial then return R.choose(s,c,rows) end
  local day=(s.repair_routes or {})[c.day]
  if initial.status~='done' or R.current(s,c) or (day and day.count>=2) then return nil end
  local counts={}
  for _,v in ipairs(rows or {}) do if id(v.key) then counts[v.key]=(counts[v.key] or 0)+1 end end
  local best
  for _,v in ipairs(rows or {}) do
    if id(v.key) and counts[v.key]==1 and id(v.map_key) and v.broken==true and v.repairable==true and v.repairing==false and type(v.distance)=='number' and v.distance>=3 and v.distance<=30 and not s.repair_daily[c.day..':'..v.key] and (not best or v.distance<best.distance or v.distance==best.distance and v.key<best.key) then best=v end
  end
  if not best then return nil end
  local n=(day and day.count or 0)+2
  return {id='repair_route:'..c.day..':'..n,kind='repair_route',day=c.day,minute=c.minute,reason=best.key,activity=best.map_key,amount=n},best
end
function R.from_effect(s,e)
  if e.kind~='repair' or not id(e.reason) or type(e.activity)~='string' or not e.activity:match('^map%d+$') or s.repair_daily[e.day..':'..e.reason] or R.current(s,{day=e.day}) then return nil end
  local first=s.repair_jobs[e.day]; local route=s.repair_routes[e.day]
  if not first then return {id='repair_job:'..e.day,kind='repair_job',day=e.day,minute=e.minute,reason=e.reason,activity=e.activity} end
  if first.status~='done' or (route and route.count>=2) then return nil end
  local n=(route and route.count or 0)+2
  return {id='repair_route:'..e.day..':'..n,kind='repair_route',day=e.day,minute=e.minute,reason=e.reason,activity=e.activity,amount=n}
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
  if e.kind~='repair' then return nil end
  local t=R.current(s,{day=e.day})
  if not t or t.target~=e.reason or e.minute<t.minute then return nil end
  if t.ordinal then
    return {id='repair_route_done:'..e.day..':'..t.ordinal,kind='repair_route_done',day=e.day,minute=e.minute,reason=t.target,activity=t.map,spell=e.id,amount=t.ordinal}
  end
  return {id='repair_job_done:'..e.day,kind='repair_job_done',day=e.day,minute=e.minute,reason=t.target,activity=t.map,spell=e.id}
end
function R.track(s,e)
  s.repair_job_source=e.kind=='repair' and {id=e.id,target=e.reason,day=e.day,minute=e.minute} or nil
  if e.kind=='repair' then
    local t=R.current(s,{day=e.day})
    if t and t.target==e.reason and e.minute>=t.minute then t.proof=s.repair_job_source end
  end
end
function R.recover(s,c)
  local t=R.current(s,c); local proof=t and t.proof
  if not proof or proof.day~=c.day or proof.minute>c.minute then return nil end
  local n=t.ordinal or 1
  return {id=n==1 and ('repair_job_done:'..c.day) or ('repair_route_done:'..c.day..':'..n),kind='repair_recovered',day=c.day,minute=c.minute,reason=t.target,activity=t.map,spell=proof.id,amount=n}
end
function R.apply(s,e)
  if not id(e.reason) or not id(e.activity) or not int(e.minute,0,1439) then return false,'invalid restoration job' end
  local t=s.repair_jobs[e.day]
  if e.kind=='repair_recovered' then
    local c=R.current(s,{day=e.day}); local p=c and c.proof
    local n=c and (c.ordinal or 1)
    local expected=n==1 and ('repair_job_done:'..e.day) or n and ('repair_route_done:'..e.day..':'..n)
    if not c or not p or e.amount~=n or e.id~=expected or e.reason~=c.target or e.activity~=c.map or e.spell~=p.id or p.target~=c.target or p.day~=e.day or p.minute<c.minute or p.minute>e.minute then return false,'missing persisted repair proof' end
    c.status='done'
    if n>1 then local d=s.repair_routes[e.day]; d.count=d.count+1 end
    s.career.artificer=(s.career.artificer or 0)+3
    return true
  end
  if e.kind=='repair_route' or e.kind=='repair_route_done' then
    local day=s.repair_routes[e.day]
    if not t or t.status~='done' or not int(e.amount,2,3) then return false,'invalid restoration route' end
    if e.kind=='repair_route' then
      if e.id~='repair_route:'..e.day..':'..e.amount or e.amount~=(day and day.count or 0)+2 or (day and day.current and day.current.status=='open') or s.repair_daily[e.day..':'..e.reason] then return false,'invalid additional restoration job' end
      if not day then day={count=0}; s.repair_routes[e.day]=day end
      day.current={ordinal=e.amount,target=e.reason,map=e.activity,minute=e.minute,status='open'}
    else
      local current=day and day.current
      local source=s.repair_job_source
      if not current or current.status~='open' or current.ordinal~=e.amount or current.target~=e.reason or current.map~=e.activity or e.id~='repair_route_done:'..e.day..':'..e.amount or not source or source.id~=e.spell or source.target~=e.reason or source.day~=e.day or source.minute~=e.minute or e.minute<current.minute then return false,'missing restoration evidence' end
      current.status='done'; day.count=day.count+1
      s.career.artificer=(s.career.artificer or 0)+3
    end
    return true
  end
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
