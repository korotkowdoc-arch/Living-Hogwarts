-- Native wages: durable at-most-once dispatch, never a second write after
-- an ambiguous result. The game save and LH3 journal are not atomic together.
local P={}
local rates={potions=30,herbology=25,beasts=35,trade=30,forage=20,explorer=40,flight=35,artificer=40}
local projects={apothecary=75,explorer=90,society=40,scholar=40,restoration=90,sanctuary=80}
local function int(n,a,b) return type(n)=='number' and n==math.floor(n) and n>=a and n<=b end
function P.track(s,e)
  local amount=e.kind=='contract_done' and rates[e.subject] or e.kind=='project_done' and projects[e.subject] or (e.kind=='repair_job_done' or e.kind=='repair_route_done' or e.kind=='repair_recovered') and 25 or e.kind=='care_job_done' and 30
  if not amount then return end
  if not s.wages[e.id] then
    s.wages[e.id]={day=e.day,minute=e.minute,amount=amount,subject=(e.kind=='repair_job_done' or e.kind=='repair_route_done' or e.kind=='repair_recovered') and 'artificer' or e.kind=='care_job_done' and 'beasts' or e.subject,status='earned'}
  end
end
function P.next(s,c,balance)
  if not int(balance,0,999999999) then return nil end
  local total=s.wage_daily[c.day] or 0
  local choices={}
  for id,w in pairs(s.wages) do
    if w.status=='earned' and c.day>=w.day and c.day-w.day<=6 and (c.day>w.day or c.minute>=w.minute) and total+w.amount<=150 and balance+w.amount<=999999999 and #id<=85 then
      choices[#choices+1]={id=id,w=w}
    end
  end
  table.sort(choices,function(a,b)
    if a.w.day~=b.w.day then return a.w.day<b.w.day end
    if a.w.minute~=b.w.minute then return a.w.minute<b.w.minute end
    return a.id<b.id
  end)
  local x=choices[1]
  if x then return {id='wage_intent:'..x.id,kind='wage_intent',day=c.day,minute=c.minute,reason=x.id,amount=x.w.amount,score=balance} end
end
function P.confirm(intent,c,after)
  if not intent or c.day~=intent.day or c.minute<intent.minute or after~=intent.score+intent.amount then return nil end
  return {id='wage_paid:'..intent.reason,kind='wage_paid',day=c.day,minute=c.minute,reason=intent.reason,amount=intent.amount,score=after}
end
function P.apply(s,e)
  local w=s.wages[e.reason]
  if not w or e.amount~=w.amount or not int(e.minute,0,1439) then return false,'invalid wage entitlement' end
  if e.kind=='wage_intent' then
    local total=s.wage_daily[e.day] or 0
    if e.id~='wage_intent:'..e.reason or w.status~='earned' or e.day<w.day or e.day-w.day>6 or (e.day==w.day and e.minute<w.minute) or total+w.amount>150 or not int(e.score,0,999999999-w.amount) then return false,'wage already reserved or unavailable' end
    w.status='reserved'; w.before=e.score; w.claim_day=e.day; w.claim_minute=e.minute
    s.wage_daily[e.day]=total+w.amount
  elseif e.kind=='wage_paid' then
    if e.id~='wage_paid:'..e.reason or w.status~='reserved' or e.day~=w.claim_day or e.minute<w.claim_minute or e.score~=w.before+w.amount then return false,'wage readback mismatch' end
    w.status='paid'
  else return false,'unknown wage event' end
  return true
end
function P.claim(s,c,view,persist,dispatch,now,preflight)
  if not view then return false,'Кошелёк недоступен или действие сейчас небезопасно' end
  local intent=P.next(s,c,view.count)
  if not intent then return false,'Нет доступной выплаты за последние семь дней' end
  if preflight and preflight(view,intent.amount)~=true then return false,'Нативная проверка кошелька отклонила выплату; повтор возможен после исправления' end
  if persist(intent)~=true then return false,'Выплата не записана, деньги не изменены' end
  local ok,after=pcall(dispatch,view,intent.amount)
  local current=now()
  local receipt=ok and current and P.confirm(intent,current,after)
  if receipt and persist(receipt)==true then return true,'Получено игровых монет: '..intent.amount end
  return false,'Выплата зарезервирована, результат не подтверждён; повтор заблокирован'
end
function P.lines(s,c,enabled,debug)
  local earned,paid,reserved=0,0,0
  for _,w in pairs(s.wages) do
    if w.status=='earned' and c.day>=w.day and c.day-w.day<=6 then earned=earned+w.amount
    elseif w.status=='paid' then paid=paid+w.amount
    elseif w.status=='reserved' then reserved=reserved+w.amount end
  end
  return {'Заработано за доступные семь дней: '..earned,'Подтверждённые выплаты всего: '..paid,'Неопределённые выплаты (не повторяются): '..reserved,'Лимит сегодня: '..(s.wage_daily[c.day] or 0)..'/150',enabled and (debug and 'Ctrl+F12 — отладочная выплата.' or 'Выплата через подтверждённую авторскую реплику. Нужен привязанный профиль и настроенная валюта.') or 'Нативные выплаты выключены.'}
end
return P
