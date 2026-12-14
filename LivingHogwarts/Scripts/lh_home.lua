-- Explicit native time advance near the player's own bed. Waiting is never sleep.
local H={}
function H.new() return {} end
function H.reset(h) h.pending=nil end
function H.minutes(c)
  if not c or type(c.minute)~='number' or c.minute<0 or c.minute>=1440 then return nil end
  if c.minute>=1200 then return 1440-c.minute+420 end
  if c.minute<420 then return 420-c.minute end
end
function H.request(h,c,bed,wall,dispatch)
  if h.pending then return false,'Ожидание уже запрошено' end
  local m=H.minutes(c)
  if not m or not bed or not bed.actor or not bed.player or not bed.map then return false,'Ожидание до утра доступно ночью у своей кровати' end
  if dispatch(m,bed)~=true then return false,'Штатное ожидание недоступно' end
  h.pending={start=c.stamp,target=c.stamp+m,player=bed.player,map=bed.map,wall=wall}
  return true,'Запрошено ожидание до 07:00'
end
function H.poll(h,c,s,wall)
  local p=h.pending
  if not p then return nil end
  if not c or not s or s.actor~=p.player or s.map~=p.map or c.stamp<p.start or wall<p.wall or wall-p.wall>30 then H.reset(h); return nil end
  if c.stamp>=p.target and c.stamp<=p.target+10 then
    H.reset(h)
    return {id='home_wait:'..c.day,kind='home_wait',day=c.day,minute=c.minute,amount=p.target-p.start,reason='morning'}
  end
  if c.stamp>p.target+10 then H.reset(h) end
end
return H
