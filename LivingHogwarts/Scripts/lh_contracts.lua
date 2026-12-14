-- Optional, player-accepted daily work. Progress is derived from verified domain events.
local C={}
C.specs={
  potions={label='Зельевар: два разных зелья',need=2,bonus=4},
  herbology={label='Травник: два разных растения',need=2,bonus=4},
  beasts={label='Смотритель: три разных существа',need=3,bonus=5},
  trade={label='Торговец: три разных проданных предмета',need=3,bonus=5},
  forage={label='Сборщик: три разных добытых ингредиента',need=3,bonus=5},
  explorer={label='Исследователь: завершить полевое поручение',need=1,bonus=5,graduate=true},
  flight={label='Лётчик: два подтверждённых отрезка полёта',need=2,bonus=5,graduate=true},
  artificer={label='Мастер восстановления: три разных восстановленных объекта',need=3,bonus=5,graduate=true}
}
C.order={'potions','herbology','beasts','trade','forage','explorer','flight','artificer'}
local function count(t) local n=0 for _ in pairs(t or {}) do n=n+1 end return n end
local function key(day,job) return day..':'..job end
function C.offers(s,c,cfg)
  local enabled={potions=cfg.observe_crafting,herbology=cfg.observe_crafting,beasts=cfg.observe_beasts,trade=cfg.observe_trade,forage=cfg.observe_inventory,explorer=cfg.field_trips,flight=cfg.observe_flight,artificer=cfg.observe_repairs}
  local out={}
  for _,job in ipairs(C.order) do
    if enabled[job] and (not C.specs[job].graduate or s.academy.completed) and (job~='explorer' or s.academy.completed or not s.field_daily[c.day]) and not s.contracts[key(c.day,job)] then
      out[#out+1]={id='contract_offer:'..key(c.day,job),kind='contract_offer',day=c.day,minute=c.minute,subject=job,amount=C.specs[job].need}
    end
  end
  return out
end
function C.apply(s,e)
  local spec=C.specs[e.subject]
  if not spec then return false,'invalid commission' end
  local k=key(e.day,e.subject); local t=s.contracts[k]
  if e.kind=='contract_offer' then
    if t or e.amount~=spec.need or (spec.graduate and not s.academy.completed) then return false,'commission already accepted or invalid objective' end
    s.contracts[k]={job=e.subject,need=spec.need,progress={},status='active'}
    return true
  elseif e.kind=='contract_done' then
    if not t or t.status~='active' or count(t.progress)<spec.need or e.amount~=spec.bonus then return false,'commission not complete' end
    t.status='done'
    t.completed_minute=e.minute
    s.career[e.subject]=(s.career[e.subject] or 0)+spec.bonus
    local rep='profession:'..e.subject
    s.reputation[rep]=math.min(100,(s.reputation[rep] or 0)+2)
    return true
  end
  return false,'unknown commission'
end
function C.source(e)
  local job,token
  if e.kind=='craft' then job=e.subject; token=e.reason
  elseif e.kind=='beast_care' then job='beasts'; token=e.npc
  elseif e.kind=='trade' and e.npc then job='trade'; token=e.npc
  elseif e.kind=='forage' then job='forage'; token=e.reason
  elseif e.kind=='field_done' then job='explorer'; token=e.id
  elseif e.kind=='flight' then job='flight'; token=e.id
  elseif e.kind=='repair' then job='artificer'; token=e.reason end
  return job,token
end
function C.track(s,e)
  local job,token=C.source(e)
  if not job or not token then return end
  local t=s.contracts[key(e.day,job)]
  if t and t.status=='active' and count(t.progress)<t.need then t.progress[token]=true end
end
function C.completions(s,c)
  local out={}
  for _,job in ipairs(C.order) do
    local k=key(c.day,job); local t=s.contracts[k]
    if t and t.status=='active' and count(t.progress)>=t.need then
      out[#out+1]={id='contract_done:'..k,kind='contract_done',day=c.day,minute=c.minute,subject=job,amount=C.specs[job].bonus}
    end
  end
  return out
end
function C.status(s,c,cfg)
  local lines={}
  for _,job in ipairs(C.order) do
    local t=s.contracts[key(c.day,job)]
    if t then lines[#lines+1]=C.specs[job].label..' — '..count(t.progress)..'/'..t.need..(t.status=='done' and ' (готово)' or '') end
  end
  if #lines==0 then lines[1]=cfg and cfg.developer_shortcuts and 'Нет принятых заданий. Ctrl+F1 — отладочное принятие.' or 'Рабочие задания появляются при соответствующей деятельности.' end
  return lines
end
return C
