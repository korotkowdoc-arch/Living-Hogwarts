-- Living Hogwarts 0.2.0: real-position observers and isolated profile runtime.
-- UE4SS resolves modules in the mod's Scripts directory.
local Core=require('lh_core')
local C=require('lh_config')
local Store=require('lh_store')
local Observe=require('lh_observe')
local Game=require('lh_game')
local store=Store.new(C.house)
local observer=Observe.new()
local s=store.state
local last_clock=nil
local actor=nil
local suspended=false
local function log(m) print('[LivingHogwarts] '..tostring(m)..'\n') end
local function valid(o) return o~=nil and o:IsValid() end
local function safe(label,fn)
  local ok,v=pcall(fn); if not ok then log(label..': '..tostring(v)); return nil end; return v
end
local function clock() return Game.clock() end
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
local function reset_session(reason)
  if store.path then suspended=true end
  store=Store.new(C.house); s=store.state
  Observe.reset(observer); last_clock=nil; actor=nil
  log('Session reset: '..reason..(suspended and '; profile detached, F11 required' or ''))
end
local function commit(e)
  if suspended then return false end
  local ok,err=Store.commit(store,e); s=store.state
  if not ok then
    if store.locked then suspended=true; log('Progress suspended: '..tostring(err)) end
    return false
  end
  if e.kind=='presence' then notify('Посещение занятия зачтено: +2 балла факультету')
  elseif e.kind=='practice' then log('Verified player spell attempt: '..e.spell)
  elseif e.kind=='encounter' then log('Observed encounter: '..e.npc) end
  return true
end
local errors=0
local pending=false
local function tick()
  local ok,err=pcall(function()
    local c=clock()
    if not c then
      if last_clock then reset_session('player unavailable') end
      return
    end
    if last_clock and c.stamp<last_clock.stamp then reset_session('clock rewind') end
    local snap=Game.snapshot(c,C)
    if snap and actor and actor~=snap.actor then reset_session('pawn changed') end
    if snap then actor=snap.actor end
    last_clock=c
    local msg=Core.tick(s,c)
    if msg then notify(msg) end
    for _,e in ipairs(Observe.sample(observer,snap,C)) do commit(e) end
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
  local explored=0 for _ in pairs(s.explored) do explored=explored+1 end
  notify(text..' | Баллы: '..s.points[s.house]..' | Участки: '..explored)
end
local function key(k,fn)
  if Key and Key[k] then safe('key '..k,function() RegisterKeyBind(Key[k],function() in_thread(fn) end) end) end
end
key('F10',status)
key('F9',function()
  local c=clock(); if c then Game.diagnostic(c,C,log) end
end)
key('F11',function()
  if not C.profile_path then log('No explicit profile configured'); return end
  local c=clock(); if not c or not Game.player() then log('Load a character first'); return end
  local loaded,err=Store.open(C.profile_path,C.house,c.stamp)
  if not loaded then log('Profile refused: '..tostring(err)); return end
  store=loaded; s=store.state; suspended=false; Observe.reset(observer)
  last_clock=c
  notify('Профиль Living Hogwarts подключён вручную')
end)
local registered={}
local function hook(path,fn)
  if registered[path] then return end
  local obj=StaticFindObject(path)
  if not valid(obj) then return end
  local ok,err=pcall(RegisterHook,path,fn)
  if ok then registered[path]=true; log('observing '..path) else log('hook unavailable: '..tostring(err)) end
end
local function probes()
  hook('/Script/Engine.PlayerController:ClientRestart',function()
    reset_session('ClientRestart')
  end)
  if C.observe_spell_start then
    hook('/Script/Phoenix.SpellTool:Start',function(ctx)
      safe('spell candidate',function()
        local obj=ctx:get()
        local class=obj:GetClass():GetFullName()
        local m=C.spell_classes[class]
        if not m or not Game.owner_is_player(obj) then log('Unverified spell candidate: '..class); return end
        local c=clock(); if not c then return end
        local k=c.day..':'..m.spell
        local n=(s.practice[k] or 0)+1
        commit{id='practice:'..k..':'..n,kind='practice',day=c.day,minute=c.minute,spell=m.spell,subject=m.subject}
      end)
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
log('0.2.0 loaded; F9 diagnostics, F10 status, F11 explicit profile. Original game saves unchanged.')
