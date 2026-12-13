-- Defaults are replaced on update; user overrides are separate and retained.
local S={}
function S.merge(base,...)
  local out={}
  for k,v in pairs(base) do out[k]=v end
  for i=1,select('#',...) do
    local cfg=select(i,...)
    if type(cfg)=='table' then
      for k,v in pairs(cfg) do
        if k=='school' and type(v)=='table' then
          local school={}
          for a,b in pairs(out.school or {}) do school[a]=b end
          for a,b in pairs(v) do school[a]=b end
          out.school=school
        else out[k]=v end
      end
    end
  end
  return out
end
local function optional(name)
  local ok,value=pcall(require,name)
  if ok then
    if type(value)=='table' then return value end
    print('[LivingHogwarts] Invalid config table: '..name)
  elseif not tostring(value):find("module '"..name.."' not found",1,true) then
    print('[LivingHogwarts] Config error: '..name..': '..tostring(value))
  end
end
function S.load()
  return S.merge(require('lh_config'),optional('lh_install_config'),optional('lh_legacy_config'),optional('lh_user_config'))
end
return S
