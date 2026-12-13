-- Historical Phoenix SDK enum values; fail closed on unknown values or mismatched identities.
local M={}
function M.kind(n)
  if n==2 then return 'graphorn' end
  if n==3 or n==4 then return 'winged' end -- SDK does not distinguish Thestral here.
end
function M.mode(v)
  local m=v and v.travel=='mount' and v.mount
  if type(m)~='table' or type(m.actor)~='string' or type(m.handler)~='string' or type(m.component)~='string' or (m.kind~='winged' and m.kind~='graphorn') then return nil end
  if m.movement==0 then return 'mount_ground' end
  if m.movement==1 and m.kind=='winged' then return 'mount_air' end
end
function M.same(a,b)
  local x,y=a and a.mount,b and b.mount
  return M.mode(a)~=nil and M.mode(b)~=nil and x.actor==y.actor and x.handler==y.handler and x.component==y.component and x.kind==y.kind
end
function M.verified(v)
  local m=v and v.travel=='mount' and v.mount
  return type(m)=='table' and type(m.actor)=='string' and type(m.handler)=='string' and type(m.component)=='string' and (m.kind=='winged' or m.kind=='graphorn')
end
return M
