-- SDK-documented callbacks. Native post hooks read output values, never override them.
-- Observes successful crafting/trading; never changes base inventory, prices or gold.
local A={}
local function valid(o) return o~=nil and o:IsValid() end
local function number(v) return type(v)=='number' and v==v and math.abs(v)<100000000 end
function A.new()
  return {potions={},plants={}}
end
function A.reset(a) a.potions={}; a.plants={} end
function A.potion_before(a,site,collector,G)
  if not valid(site) then return end
  local key=site:GetFullName()
  a.potions[key]=nil
  if not G.is_player_id(collector) then return end
  local st=site:GetBrewingSiteState()
  if not valid(st) then return end
  local item=G.item_id(st:GetPotionID())
  local count=st:GetUncollectedYield()
  if item and number(count) and count>0 and count<=1000 then a.potions[key]={item=item,count=count} end
end
function A.potion_after(a,site,collector,success,left,G)
  if not valid(site) then return nil end
  local key=site:GetFullName(); local before=a.potions[key]; a.potions[key]=nil
  if not before or success~=true or not G.is_player_id(collector) or not number(left) or left<0 or left>=before.count then return nil end
  return {kind='craft',subject='potions',reason=before.item,amount=before.count-left}
end
function A.herb_before(a,plot,collector,G)
  if not valid(plot) then return end
  local key=plot:GetFullName(); a.plants[key]=nil
  if not G.is_player_id(collector) then return end
  local st=plot:GetPlotState()
  if not valid(st) then return end
  local item=G.item_id(st:GetPlantID())
  local ratio=st:GetGrowthProgressRatio()
  local yield=st:GetYield()
  if item and number(ratio) and ratio>=0.99 and number(yield) and yield>0 then
    a.plants[key]={item=item,ratio=ratio}
  end
end
function A.herb_after(a,plot,collector,G)
  if not valid(plot) then return nil end
  local key=plot:GetFullName(); local before=a.plants[key]; a.plants[key]=nil
  if not before or not G.is_player_id(collector) then return nil end
  local st=plot:GetPlotState()
  if not valid(st) then return nil end
  local raw=G.text(st:GetPlantID())
  local ratio=st:GetGrowthProgressRatio()
  -- No invented yield count: one observed harvest cycle. Fail closed if state is ambiguous.
  if raw and raw:lower()=='none' or number(ratio) and ratio<before.ratio-0.01 then
    return {kind='craft',subject='herbology',reason=before.item,amount=1}
  end
end
function A.trade(vendor,count,earned,G)
  local id=G.item_id(vendor)
  if not id or not number(count) or count~=math.floor(count) or count<=0 or not number(earned) or earned~=math.floor(earned) or earned<=0 then return nil end
  return {kind='trade',reason=id,amount=earned}
end
function A.event(e,c,sequence)
  if not e then return nil end
  e.day=c.day; e.minute=c.minute
  e.id=string.format('%s:%d:%d',e.kind,c.day,sequence)
  return e
end
return A
