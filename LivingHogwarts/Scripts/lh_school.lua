-- Fieldwork and qualifications based on replayable, verified gameplay.
local S={}
local subjects={'charms','defence','transfiguration','potions','herbology','beasts'}
local names={charms='Заклинания',defence='Защита',transfiguration='Трансфигурация',potions='Зельеварение',herbology='Травология',beasts='Уход за существами'}
function S.exam_status(state,subject)
  local done,days=0,{}
  for k,v in pairs(state.assignments) do
    local day,sub=k:match('^(%d+):([^:]+):')
    if sub==subject and v=='done' and not days[day] then days[day]=true; done=done+1 end
  end
  local xp=state.xp[subject] or 0
  local tier=(state.qualifications or {})[subject] or 0
  return {tier=tier,days=done,xp=xp,required_days=(tier+1)*3,required_xp=(tier+1)*15}
end
function S.qualification(state,c,subject)
  local q=S.exam_status(state,subject)
  if q.tier>=3 or q.days<q.required_days or q.xp<q.required_xp then return nil end
  return {kind='qualification',id='qualification:'..subject..':'..(q.tier+1),day=c.day,minute=c.minute,subject=subject,amount=q.tier+1}
end
function S.status(state,c)
  local list={}
  for _,sub in ipairs(subjects) do
    local q=S.exam_status(state,sub)
    list[#list+1]=names[sub]..': '..q.tier..'/3, практикумы '..q.days..'/'..q.required_days
  end
  return table.concat(list,' | ')
end
return S
