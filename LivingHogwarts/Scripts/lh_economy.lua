-- Paired inventory samples around actual engine transactions. No writes to inventory.
local E={}
local function int(n,a,b) return type(n)=='number' and n==math.floor(n) and n>=a and n<=b end
function E.new() return {stack={}} end
function E.reset(s) s.stack={} end
local function valid(v)
  return v and type(v.key)=='string' and type(v.item)=='string' and int(v.count,0,100000000)
end
function E.before(s,kind,v,c,quantity,reason)
  local p={kind=kind}
  if valid(v) and c and int(quantity,1,100000) then
    p.view=v; p.stamp=c.stamp; p.quantity=quantity; p.reason=reason
    -- A nested mutation of the same inventory key makes the outer delta ambiguous.
    for _,old in ipairs(s.stack) do
      if old.view and old.view.key==v.key then old.tainted=true end
    end
  end
  s.stack[#s.stack+1]=p
end
function E.after(s,kind,v,c,quantity,reason,earned)
  local p=table.remove(s.stack)
  if not p or p.kind~=kind then E.reset(s); return nil end
  if p.tainted or not p.view or not valid(v) or not c or p.stamp~=c.stamp or p.view.key~=v.key or quantity~=p.quantity or reason~=p.reason then return nil end
  if kind=='sale' then
    if type(reason)~='string' or not int(earned,1,99999999) or p.view.count-v.count~=quantity then return nil end
    return {kind='trade',reason=reason,amount=earned,npc=v.item,score=quantity}
  end
  if kind=='expense' or kind=='debit_probe' or kind=='food_used' then
    local spent=p.view.count-v.count
    if not int(spent,1,quantity) then return nil end
    return {kind=kind,reason=v.item,amount=spent,holder=v.holder,variation=v.variation}
  end
  local actual=v.count-p.view.count
  if not int(actual,1,quantity) then return nil end
  if kind=='purchase' then return {kind='purchase',reason=v.item,amount=actual}
  elseif kind=='forage' then return {kind='forage',reason=v.item,amount=actual} end
end
return E
