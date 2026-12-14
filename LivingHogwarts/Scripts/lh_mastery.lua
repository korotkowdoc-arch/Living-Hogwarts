-- Progression from confirmed successful spell effects, not button presses.
-- Native modifier is optional and applied as a compare-and-restore lease.
local M={}
local schools={charms=true,defence=true,transfiguration=true}
local forbidden={avada_kedavra=true,crucio=true,imperio=true}
local function finite(n) return type(n)=='number' and n==n and math.abs(n)<100 end
local function eq(a,b) return finite(a) and finite(b) and math.abs(a-b)<0.0001 end
function M.track(s,e)
  if e.kind~='spell' or not schools[e.subject] or forbidden[e.spell] then return end
  local t=s.mastery[e.spell] or {subject=e.subject,days={},hits=0}
  if t.subject~=e.subject then return end
  local n=t.days[e.day] or 0
  if n<5 then t.days[e.day]=n+1; t.hits=t.hits+1 end
  s.mastery[e.spell]=t
end
function M.rank(t)
  if not t then return 0 end
  local days=0; for _ in pairs(t.days) do days=days+1 end
  if days>=7 and t.hits>=30 then return 3 end
  if days>=4 and t.hits>=15 then return 2 end
  if days>=2 and t.hits>=6 then return 1 end
  return 0
end
function M.bonus(s)
  local total=0
  for _,t in pairs(s.mastery or {}) do total=total+M.rank(t) end
  return math.min(0.15,total*0.015)
end
-- Reparo has its own non-combat proficiency based on actual restored objects.
-- Kept separate from hit/cooldown mastery to avoid double-counting a cast.
function M.repair_rank(s)
  local days,seen,total=0,{},0
  for k in pairs(s.repair_daily or {}) do
    local day=k:match('^(%d+):')
    if day then if not seen[day] then seen[day]=true; days=days+1 end; total=total+1 end
  end
  local rank=days>=15 and total>=25 and 3 or days>=7 and total>=12 and 2 or days>=3 and total>=5 and 1 or 0
  return rank,days,total
end
function M.lines(s)
  local out={'Мастерство: подтверждённые эффекты в разные игровые дни. До пяти результатов одного заклинания в день.'}
  local spells={}
  for spell,t in pairs(s.mastery or {}) do spells[#spells+1]={spell=spell,t=t} end
  table.sort(spells,function(a,b) return a.spell<b.spell end)
  for _,v in ipairs(spells) do out[#out+1]=v.spell..': '..M.rank(v.t)..'/3 | результаты '..v.t.hits end
  if #spells==0 then out[#out+1]='Пока нет подтверждённых эффектов.' end
  out[#out+1]='Потенциальная прибавка к штатному коэффициенту перезарядки: '..(math.floor(M.bonus(s)*1000+0.5)/10)..'%'
  return out
end
function M.new() return {} end
-- The adapter supplies a snapshot of the controlled pawn and reads back
-- the actual engine value after every write. No multiplication of prior writes.
function M.release(m,view,write)
  local owned=m.owned
  if not owned then return true end
  if not view then return false end -- retain lease while temporarily unreadable
  if view.actor~=owned.actor or view.profile~=owned.profile then m.owned=nil; return false end
  if not eq(view.rate,owned.applied) then m.owned=nil; m.blocked=owned.actor; return false end
  local actual=write(view,owned.base)
  if eq(actual,owned.base) then m.owned=nil; return true end
  return false
end
function M.reset(m) m.owned=nil; m.blocked=nil end
function M.tick(m,view,state,enabled,write)
  if not view then return end
  if m.blocked and m.blocked~=view.actor then m.blocked=nil end
  if m.owned and (m.owned.actor~=view.actor or m.owned.profile~=view.profile) then m.owned=nil end
  local desired=1+M.bonus(state)
  if not enabled or view.safe~=true or view.combat~=true or desired<=1 then
    M.release(m,view,write); return
  end
  if m.blocked==view.actor then return end
  if m.owned then
    if not eq(view.rate,m.owned.applied) then m.owned=nil; m.blocked=view.actor; return end
    -- Freeze the modifier until combat ends, avoiding changes mid-fight.
    return
  end
  if not eq(view.rate,1) then m.blocked=view.actor; return end
  local actual=write(view,desired)
  if eq(actual,desired) then
    m.owned={actor=view.actor,profile=view.profile,base=1,applied=actual}
  elseif finite(actual) and not eq(actual,1) then
    -- Unexpected native clamp: attempt compare-and-restore on next tick.
    m.owned={actor=view.actor,profile=view.profile,base=1,applied=actual}
    m.blocked=view.actor
    M.release(m,{actor=view.actor,profile=view.profile,rate=actual},write)
  else m.blocked=view.actor end
end
return M
