-- Explicit control of native systemic companions, never forced/story companions.
local M={}
function M.new() return {} end
function M.reset(s) s.owned=nil; s.pending=nil end
function M.request(s,c,recent,now,dispatch)
  if s.pending then return false,'Запрос уже ожидает подтверждения' end
  if not c or c.safe~=true or c.disabled~=false or c.forced~=false then return false,'Сейчас игра не разрешает смену спутника' end
  local id,raw,enable
  if s.owned then
    if c.primary~=s.owned.id or c.following~=true or c.any~=true then
      s.owned=nil; return false,'Спутник изменён игрой; управление сброшено'
    end
    id=s.owned.id; raw=s.owned.raw; enable=false
  else
    if c.any~=false or c.primary~=nil or c.following~=false then return false,'Уже есть игровой спутник' end
    if not recent or c.target~=recent or not c.unlocked or not c.unlocked[recent] then return false,'Сначала поговори с доступным спутником поблизости' end
    id=recent; raw=c.unlocked[id]; enable=true
  end
  if dispatch(raw,enable)~=true then return false,'Не удалось передать запрос игре' end
  s.pending={id=id,raw=raw,enable=enable,deadline=now+15}
  return true,enable and 'Приглашение передано игре' or 'Запрос на прощание передан игре'
end
function M.poll(s,c,now)
  if not c or c.forced~=false then
    if s.pending or s.owned then M.reset(s); return 'Управление спутником передано игре' end
    return nil
  end
  local p=s.pending
  if p then
    if p.enable and c.primary==p.id and c.following==true and c.any==true then
      s.owned={id=p.id,raw=p.raw}; s.pending=nil; return 'Спутник присоединился: '..p.id
    elseif not p.enable and c.any==false and c.primary==nil and c.following==false then
      s.owned=nil; s.pending=nil; return 'Спутник завершил сопровождение'
    elseif now>=p.deadline then
      s.pending=nil
      if p.enable or c.primary~=p.id or c.following~=true then s.owned=nil end
      return 'Игра не подтвердила запрос; автоматического повтора нет'
    end
  elseif s.owned and (c.primary~=s.owned.id or c.following~=true or c.any~=true) then s.owned=nil end
end
return M
