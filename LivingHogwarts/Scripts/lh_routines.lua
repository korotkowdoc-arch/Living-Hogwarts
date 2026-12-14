-- Persistent observations of real NPC station use. Inference is advisory
-- only: it never changes the NPC schedule or treats a plan as consent.
local R={}
local station={chair=true,bookshelf=true,dining=true}
local function integer(x,a,b) return type(x)=='number' and x==math.floor(x) and x>=a and x<=b end
local function slot(m) return math.floor(m/120) end
local function key(day,npc,bucket) return day..':'..npc..':'..bucket end
function R.events(state,n,s)
  if not n or not s or not s.clock or n.map~=s.map or n.stamp~=s.clock.stamp or n.wall~=s.wall or s.travel~='foot' or s.combat~=false or s.asleep~=false then return {} end
  local c=s.clock
  local left=8-(state.routine_daily[c.day] or 0)
  if left<=0 then return {} end
  local rows={}
  for id,v in pairs(n.list or {}) do
    if #id<=65 and state.relationships[id] and station[v.station] and v.combat==false and v.sleeping==false and v.transit==false and v.waiting==false and v.interacting==false and type(v.distance)=='number' and v.distance>=0 and v.distance<=30 and not state.npc_routines[key(c.day,id,slot(c.minute))] then
      rows[#rows+1]=v
    end
  end
  table.sort(rows,function(a,b) if a.distance~=b.distance then return a.distance<b.distance end return a.id<b.id end)
  local out={}
  for i=1,math.min(left,#rows) do
    local v=rows[i]
    out[#out+1]={id='npc_routine:'..key(c.day,v.id,slot(c.minute)),kind='npc_routine',npc=v.id,day=c.day,minute=c.minute,reason=v.station}
  end
  return out
end
function R.apply(state,e)
  if type(e.npc)~='string' or #e.npc>65 or not state.relationships[e.npc] or not station[e.reason] or not integer(e.minute,0,1439) then return false,'invalid routine observation' end
  local k=key(e.day,e.npc,slot(e.minute))
  if e.id~='npc_routine:'..k or state.npc_routines[k] or (state.routine_daily[e.day] or 0)>=8 then return false,'duplicate or daily routine limit' end
  state.npc_routines[k]={day=e.day,npc=e.npc,minute=e.minute,station=e.reason}
  state.routine_daily[e.day]=(state.routine_daily[e.day] or 0)+1
  -- Keep bounded recent state; historical events are still in the journal.
  for id,v in pairs(state.npc_routines) do if e.day-v.day>13 then state.npc_routines[id]=nil end end
  for d in pairs(state.routine_daily) do if e.day-d>13 then state.routine_daily[d]=nil end end
  return true
end
local activities={study={bookshelf=true},meal={dining=true},relax={chair=true},outing=station,any=station,talk=station,walk=station,adventure=station}
function R.recommend(state,c,npc,activity)
  local allowed=activities[activity or 'any']
  if not allowed then return nil end
  local groups={}
  for _,v in pairs(state.npc_routines) do
    if v.npc==npc and v.day<c.day and c.day-v.day<=14 and allowed[v.station] then
      local k=slot(v.minute)..':'..v.station
      local g=groups[k] or {days=0,sum=0,station=v.station,seen={}}
      if not g.seen[v.day] then g.seen[v.day]=true; g.days=g.days+1; g.sum=g.sum+v.minute end
      groups[k]=g
    end
  end
  local best
  local duration=activity=='outing' and 180 or 60
  for _,g in pairs(groups) do
    local mean=math.floor(g.sum/g.days)
    -- Start 15 minutes before typical observed time, but never in the past.
    local start=math.max(c.minute+15,mean-15)
    if g.days>=3 and mean>=c.minute+15 and mean<=c.minute+240 and start+duration<1440 and (not best or g.days>best.days or (g.days==best.days and start<best.start) or (g.days==best.days and start==best.start and g.station<best.station)) then best={start=start,days=g.days,station=g.station} end
  end
  return best
end
function R.lines(state,c,labels)
  local rows={}
  for npc in pairs(state.relationships) do
    local rec=R.recommend(state,c,npc,'any')
    if rec then rows[#rows+1]={npc=npc,rec=rec} end
  end
  table.sort(rows,function(a,b) if a.rec.start~=b.rec.start then return a.rec.start<b.rec.start end return a.npc<b.npc end)
  local out={'Личные планы учитывают подтверждённые занятия знакомых в предыдущие дни. Это вероятное время встречи, не обещание присутствия.'}
  local labels_station={chair='сиденье',bookshelf='книжный шкаф',dining='обеденное место'}
  for i=1,math.min(8,#rows) do
    local v=rows[i]; local r=v.rec
    out[#out+1]=((labels or {})[v.npc] or v.npc)..' — '..string.format('%02d:%02d',math.floor(r.start/60),r.start%60)..' | '..labels_station[r.station]..' | '..r.days..' дн.'
  end
  if #rows==0 then out[#out+1]='Пока недостаточно повторных наблюдений в подходящее время.' end
  return out
end
return R
