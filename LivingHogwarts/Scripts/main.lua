-- Living Hogwarts 0.1.0: read-only game adapter, native HUD schedule reminders.
-- UE4SS resolves modules in the mod's Scripts directory.
local Core=require('lh_core')
local C=require('lh_config')
local s=Core.new(C.house)
local function log(m) print('[LivingHogwarts] '..tostring(m)..'\n') end
local function valid(o) return o~=nil and o:IsValid() end
local function safe(label,fn)
  local ok,v=pcall(fn); if not ok then log(label..': '..tostring(v)); return nil end; return v
end
local function clock()
  local p=FindFirstOf('Biped_Player'); local q=FindFirstOf('Scheduler')
  if not valid(p) or not valid(q) then return nil end
  local day=q:GetDayOfTheMonth()
  local c=Core.clock(q:GetCalendarYear(),q:GetMonthOfTheYear(),day,math.floor(q:GetMinuteOfTheDay()))
  if day~=q:GetDayOfTheMonth() then return nil end
  return c
end
local function notify(msg)
  log(msg)
  if not C.notifications then return end
  safe('HUD',function()
    local hud=FindFirstOf('PhoenixHUD')
    if valid(hud) and valid(hud.HUDWidgetRef) and valid(hud.HUDWidgetRef.TextNotificationPanel) then
      hud.HUDWidgetRef.TextNotificationPanel:AddNotification(msg)
    end
  end)
end
local errors=0
local pending=false
local function tick()
  local ok,err=pcall(function()
    local c=clock(); if not c then return end
    local msg=Core.tick(s,c)
    if msg then notify(msg) end
  end)
  if not ok then errors=errors+1; if errors<=3 then log('clock unavailable: '..tostring(err)) end else errors=0 end
end
local function in_thread(fn)
  if pending then return end
  pending=true
  local ok,err=pcall(ExecuteInGameThread,function() pending=false; safe('game thread',fn) end)
  if not ok then pending=false; log(err) end
end
local function status()
  local c=clock(); if not c then log('No loaded character / scheduler'); return end
  local l=Core.active(c)
  local n,offset=Core.next_lesson(c)
  local text=string.format('%s %02d:%02d',c.date,math.floor(c.minute/60),c.minute%60)
  if l then text=text..' | '..l[4] elseif n then text=text..string.format(' | %s %02d:%02d (+%d дн.)',n[4],math.floor(n[1]/60),n[1]%60,offset) end
  notify(text)
end
local function key(k,fn)
  if Key and Key[k] then safe('key '..k,function() RegisterKeyBind(Key[k],function() in_thread(fn) end) end) end
end
key('F10',status)
local registered={}
local function hook(path,fn)
  if registered[path] then return end
  local obj=StaticFindObject(path)
  if not valid(obj) then return end
  local ok,err=pcall(RegisterHook,path,fn)
  if ok then registered[path]=true; log('observing '..path) else log('hook unavailable: '..tostring(err)) end
end
local function probes()
  if C.observe_spell_start then
    hook('/Script/Phoenix.SpellTool:Start',function(ctx)
      safe('spell candidate',function() log('candidate spell (owner unverified): '..ctx:get():GetClass():GetFullName()) end)
    end)
  end
  if C.observe_meals then
    for _,size in ipairs({'Small','Large'}) do
      local name='ABL_EatFood'..size
      hook('/Game/Pawn/Student/Abilities/Interactions/PartialBody/'..name..'.'..name..'_C:OnAbilityStart',function()
        log('candidate meal (owner/completion unverified): '..name)
      end)
    end
  end
end
local ticks=0
LoopAsync(math.max(1000,C.interval_ms),function()
  in_thread(function()
    tick(); ticks=ticks+1
    if ticks%15==1 and C.diagnostics then safe('probes',probes) end
  end)
  return false
end)
log('0.1.0 loaded; read-only calendar; F10 status. No gameplay writes.')
