-- Engine adapter: only samples controlled pawn, actual coordinates and exact configured classes.
local Core=require('lh_core')
local G={}
local Mount=require('lh_mount')
local helpers
pcall(function() helpers=require('UEHelpers') end)
local function valid(o) return o~=nil and o:IsValid() end
local function safe(f) local ok,v=pcall(f); if ok then return v end end
-- Match the same controller, rider, mount handler and active creature.
-- These are reflected SDK properties, never raw offsets or possession writes.
local function mount_control(pc,creature,playerclass)
  return safe(function()
    if not valid(creature) or creature:IsActivePlayerMount()~=true or creature:IsDead()~=false then return nil end
    local comp=creature:GetMountComponent()
    if not valid(comp) then return nil end
    local handler=comp:GetMountHandler()
    local rider=comp.RiderCharacter
    if not valid(handler) or not valid(rider) or not rider:IsA(playerclass) or rider:IsDead()~=false or rider:GetIsOnAMountOrInTransition()~=true then return nil end
    local function same(a,b) return valid(a) and valid(b) and a:GetFullName()==b:GetFullName() end
    if not same(comp.OwnerCreatureCharacter,creature) or not same(handler.CreatureCharacter,creature) or not same(handler.RiderCharacter,rider) or not same(handler.RiderController,pc) or not (same(pc.Pawn,creature) or same(pc.Pawn,rider)) then return nil end
    local kind=Mount.kind(handler.CreatureMountType)
    local movement=comp:GetMovementState()
    if not kind or type(movement)~='number' or movement~=math.floor(movement) or movement<0 or movement>3 then return nil end
    return {player=rider,pawn=creature,controller=pc,travel='mount',mount={actor=creature:GetFullName(),handler=handler:GetFullName(),component=comp:GetFullName(),kind=kind,movement=movement}}
  end)
end
function G.controlled()
  return safe(function()
    if not helpers then return nil end
    local pc=helpers:GetPlayerController()
    if not valid(pc) or not valid(pc.Pawn) then return nil end
    local pawn=pc.Pawn
    local playerclass=StaticFindObject('/Script/Phoenix.Biped_Player')
    if not valid(playerclass) then return nil end
    local broomclass=StaticFindObject('/Script/Phoenix.FlyingBroom')
    if pawn:IsA(playerclass) then
      local mounted=safe(function() return pawn:GetIsOnAMountOrInTransition() end)
      if mounted==true then
        local match=nil
        for _,broom in ipairs(safe(function() return FindAllOf('FlyingBroom') end) or {}) do
          local same=safe(function()
            return valid(broom) and valid(broom.MountedCharacter) and broom.MountedCharacter:GetFullName()==pawn:GetFullName()
          end)
          if same then
            if match then return {player=pawn,pawn=pawn,controller=pc,travel='mount'} end
            match=broom
          end
        end
        if match then return {player=pawn,pawn=match,controller=pc,travel='broom'} end
        local ride
        for _,h in ipairs(safe(function() return FindAllOf('CreatureMountHandler') end) or {}) do
          local candidate=safe(function()
            if valid(h) and valid(h.RiderCharacter) and h.RiderCharacter:GetFullName()==pawn:GetFullName() then return mount_control(pc,h.CreatureCharacter,playerclass) end
          end)
          if candidate then
            if ride then return {player=pawn,pawn=pawn,controller=pc,travel='mount'} end
            ride=candidate
          end
        end
        return ride or {player=pawn,pawn=pawn,controller=pc,travel='mount'}
      end
      return {player=pawn,pawn=pawn,controller=pc,travel='foot'}
    end
    if not valid(broomclass) or not pawn:IsA(broomclass) then
      local creatureclass=StaticFindObject('/Script/Phoenix.Creature_Character')
      if valid(creatureclass) and pawn:IsA(creatureclass) then return mount_control(pc,pawn,playerclass) end
      return nil
    end
    local rider=pawn.MountedCharacter
    if not valid(rider) or not rider:IsA(playerclass) then return nil end
    return {player=rider,pawn=pawn,controller=pc,travel='broom'}
  end)
end
function G.player()
  local controlled=G.controlled()
  return controlled and controlled.player or nil
end
function G.clock()
  local p=G.player()
  -- Legacy read-only reminder path if UEHelpers unavailable; never awards progress.
  local q=FindFirstOf('Scheduler')
  if not valid(p or FindFirstOf('Biped_Player')) or not valid(q) then return nil end
  local d=q:GetDayOfTheMonth()
  local c=Core.clock(q:GetCalendarYear(),q:GetMonthOfTheYear(),d,math.floor(q:GetMinuteOfTheDay()))
  if d~=q:GetDayOfTheMonth() then return nil end
  return c
end
local function pos(p)
  local v=p:K2_GetActorLocation()
  return {x=v.X,y=v.Y,z=v.Z}
end
function G.snapshot(c,cfg)
  local controlled=G.controlled()
  if not controlled then return nil end
  local p=controlled.player
  local actor=p:GetFullName()
  local map=actor:match(' (%S+)%.PersistentLevel%.')
  if not map or controlled.pawn:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
  local s={clock=c,actor=actor,map=map,pos=pos(controlled.pawn),wall=os.time(),npcs={},travel=controlled.travel}
  if controlled.travel=='broom' then
    s.onfoot=false; s.asleep=false
    s.flight=safe(function()
      local broom=controlled.pawn
      return {actor=broom:GetFullName(),boost=broom:IsInBoost(),hover=broom:IsInHoverMode(),force_landing=broom:IsForceLanding(),meter=broom:GetBoostMeterAmount(),max_meter=broom:GetMaxBoostMeter()}
    end)
    return s
  end
  if controlled.travel=='mount' then
    s.onfoot=false; s.mount=controlled.mount
    return s
  end
  for class,id in pairs(cfg.npc_classes or {}) do
    local a=safe(function() return FindAllOf(class) end)
    -- An ambiguous class is not a named character.
    if a and #a==1 then
      local n=a[1]
      local np=safe(function()
        if valid(n) and n:GetFullName():match(' (%S+)%.PersistentLevel%.')==map and n:GetFullName()~=actor then return pos(n) end
      end)
      if np then s.npcs[id]=np end
    end
  end
  if cfg.observe_life or cfg.field_trips or cfg.shared_practice or cfg.observe_stations or cfg.npc_life or cfg.observe_journeys then
    s.combat=safe(function() return p:InCombatMode() end)
    s.asleep=safe(function()
      local state=p:GetCharacterStateInfo()
      if valid(state) then return state:IsAsleep() end
    end)
    -- CharacterMovement mode 1/2 is UE Walking/NavWalking, not swimming/flying.
    s.onfoot=safe(function()
      local mode=p.CharacterMovement.MovementMode
      return p:GetIsOnAMountOrInTransition()==false and (mode==1 or mode==2)
    end)
    s.companion=safe(function()
      local mgr=FindFirstOf('CompanionManager')
      if not valid(mgr) or mgr:HasPrimaryFollowingCompanion()~=true then return nil end
      local npc=mgr:GetPrimaryCompanionPawn()
      local id=G.npc_id(npc)
      if not id or npc:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map or npc:IsDead()~=false then return nil end
      return {id=id,pos=pos(npc)}
    end)
  end
  if cfg.observe_stations then s.station=G.station_context(p,s) end
  if cfg.school and cfg.school.auto_regions then s.room=G.room_context(s.map) end
  return s
end
function G.text(v)
  if type(v)=='string' then return v end
  return safe(function() return v:ToString() end)
end
function G.same_player(obj)
  local p=G.player()
  return safe(function() return valid(p) and valid(obj) and p:GetFullName()==obj:GetFullName() end)==true
end
function G.identity()
  if not G.player() then return nil end
  return safe(function()
    local ui=FindFirstOf('UIManager')
    if not valid(ui) then return nil end
    local raw=G.text(ui:GetPlayerHouse())
    local name=G.text(ui:GetPlayerName())
    local h=raw and raw:lower():gsub('[ _%-]','')
    local localized={['Гриффиндор']='gryffindor',['Слизерин']='slytherin',['Когтевран']='ravenclaw',['Пуффендуй']='hufflepuff'}
    h=localized[raw] or h
    local enum=safe(function() return ui:GetPlayerHouseEnum() end)
    local by_enum=({[0]='gryffindor',[1]='hufflepuff',[2]='ravenclaw',[3]='slytherin'})[enum]
    if by_enum then h=by_enum end
    local ok=false for _,v in ipairs(Core.houses) do if v==h then ok=true end end
    if not ok or not name or #name==0 or #name>200 then return nil end
    return {name=name,house=h}
  end)
end
function G.spell(obj)
  return safe(function()
    if not valid(obj) or obj:IsToolUsedByPlayer()~=true or not G.same_player(obj:GetCharacterActor()) then return nil end
    return G.text(obj:GetSpellType())
  end)
end
function G.item_id(value)
  local id=G.text(value)
  if type(id)~='string' or not id:match('^[%w_:%-%.]+$') or #id>60 or id:lower()=='none' then return nil end
  return id:lower()
end
function G.player_id()
  local p=G.player()
  return safe(function() if valid(p) then return G.item_id(p:GetCharacterID()) end end)
end
function G.is_player_id(value)
  local id=G.player_id()
  return id~=nil and id==G.item_id(value)
end
-- Native cooldown rate; use only the controlled player, exact identity and a
-- compare-before-write guard. Never set spell definitions or other pawns.
function G.cooldown_view()
  return safe(function()
    local ctl=G.controlled(); if not ctl then return nil end
    local p=ctl.player; local identity=G.identity()
    if not valid(p) or not identity then return nil end
    local rate=p:GetCooldownRateScale()
    if type(rate)~='number' or rate~=rate or rate<0 or rate>100 then return nil end
    local combat=p:InCombatMode()
    local ui=FindFirstOf('UIManager'); local st=p:GetCharacterStateInfo()
    local safe_state=ctl.travel=='foot' and p:IsDead()==false and valid(st) and st:IsAsleep()==false and st:IsDueling()==false and valid(ui) and ui:IsAsyncScreenLoadInProgress()==false
    return {actor=p:GetFullName(),profile=identity.house..':'..identity.name,rate=rate,combat=combat,safe=safe_state}
  end)
end
function G.cooldown_write(expected,value)
  return safe(function()
    if type(value)~='number' or value<1 or value>1.1501 or not expected then return nil end
    local v=G.cooldown_view(); local p=G.player()
    if not v or not valid(p) or p:GetFullName()~=v.actor or v.actor~=expected.actor or v.profile~=expected.profile or math.abs(v.rate-expected.rate)>0.0001 then return nil end
    if value>1 and (v.safe~=true or v.combat~=true or math.abs(v.rate-1)>0.0001) then return nil end
    p:SetCooldownRateScale(value)
    return p:GetCooldownRateScale()
  end)
end
function G.spell_cooldown_view(obj)
  return safe(function()
    local raw=G.spell(obj); local v=G.cooldown_view()
    if not raw or not v or v.safe~=true or v.combat~=true or math.abs(v.rate-1)>0.0001 then return nil end
    return {actor=v.actor,profile=v.profile,tool=obj:GetFullName(),raw=raw}
  end)
end
function G.adjust_spell_cooldown(obj,req)
  local attempted=false; local before,after
  local ok=pcall(function()
    local v=G.spell_cooldown_view(obj); local p=G.player()
    if not v or not valid(p) or p:GetFullName()~=v.actor or not req or not req.view or v.actor~=req.view.actor or v.profile~=req.view.profile or v.tool~=req.view.tool or v.raw~=req.view.raw then return end
    if type(req.name)~='string' or not req.name:match('^[%w_]+$') or type(req.seconds)~='number' or req.seconds~=req.seconds or math.abs(req.seconds)>1.5 or math.abs(req.seconds)<0.05 then return end
    local name=FName(req.name)
    before=p:GetCooldownPercentByName(name)
    -- Refuse unknown scale, ready spell, or a cooldown not yet started.
    if type(before)~='number' or not (before>0 and before<1) then return end
    attempted=true
    p:AdjustCooldown(name,req.seconds,false)
    after=p:GetCooldownPercentByName(name)
  end)
  return {attempted=attempted,before=before,after=ok and after or nil}
end
function G.npc_id(obj)
  return safe(function()
    if not valid(obj) or G.same_player(obj) or not obj:IsA(StaticFindObject('/Script/Phoenix.Biped_Character')) then return nil end
    local id=G.text(obj:GetCharacterID())
    if not id or not id:match('^[%w_:%-%.]+$') or #id>75 or id:lower()=='none' or id:lower()=='player0' then return nil end
    return id:lower()
  end)
end
function G.owner_is_player(obj)
  local p=G.player()
  if not valid(p) then return false end
  local name=p:GetFullName()
  for i=1,5 do
    if not valid(obj) then return false end
    if obj:GetFullName()==name then return true end
    obj=safe(function() return obj:GetOwner() end)
  end
  return false
end
local function companion_manager()
  local list=FindAllOf('CompanionManager')
  if not list or #list~=1 or not valid(list[1]) then return nil end
  return list[1]
end
function G.companion_context(recent,full,meeting)
  return safe(function()
    local mgr=companion_manager()
    if not mgr then return nil end
    local forced=G.text(mgr:GetForcedCompanionName())
    local raw=G.text(mgr:GetPrimaryCompanionNameBP())
    if not forced or not raw then return nil end
    local primary=raw~='' and raw:lower()~='none' and G.item_id(raw) or nil
    if raw~='' and raw:lower()~='none' and not primary then return nil end
    local c={forced=forced~='' and forced:lower()~='none',primary=primary,
      any=mgr:HasAnyCompanion(),following=mgr:HasPrimaryFollowingCompanion(),disabled=mgr:AreSystemicCompanionsDisabled(),safe=false}
    if not full then return c end
    local ctl=G.controlled(); local p=ctl and ctl.player
    if not valid(p) or ctl.travel~='foot' or p:IsDead()~=false or p:InCombatMode()~=false or p.CharacterMovement.MovementMode~=1 then return c end
    if meeting then
      local ui=FindFirstOf('UIManager')
      if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(ctl.controller) or ctl.controller:IsMoveInputIgnored()~=false then return c end
    end
    local st=p:GetCharacterStateInfo()
    if not valid(st) or st:IsAsleep()~=false then return c end
    local cc=p.ConversationComponent
    if not valid(cc) then return c end
    local conversation=cc:GetCurrentConversation()
    if valid(conversation) and valid(conversation.CurrentConversation) then return c end
    c.safe=true
    if not recent or c.any~=false then return c end
    local list=FindAllOf('Biped_Character')
    local pp=pos(p); local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not map or not list then return c end
    local count,match=0,nil
    for _,npc in ipairs(list) do
      if G.npc_id(npc)==recent and npc:GetFullName():match(' (%S+)%.PersistentLevel%.')==map then
        count=count+1; match=npc
      end
    end
    if count~=1 or not valid(match) or match:IsDead()~=false then return c end
    local np=pos(match); local limit=meeting and 300 or 450
    if (pp.x-np.x)^2+(pp.y-np.y)^2+(pp.z-np.z)^2>limit^2 then return c end
    if meeting then
      local state=match:GetCharacterStateInfo()
      if match:InCombatMode()~=false or not valid(state) or state:IsAsleep()~=false then return c end
      local pm=FindAllOf('PopulationManager') or {}
      if #pm~=1 or not valid(pm[1]) then return c end
      local se=pm[1]:GetScheduledEntityFromActor(match,false)
      if not valid(se) or se:IsEnabled()~=true or se:CurrentlyInFlesh()~=true or not valid(se:GetFlesh()) or se:GetFlesh():GetFullName()~=match:GetFullName() or se:IsInPlayerInteraction()~=false or se:IsInTransit()~=false or se:IsWaitingForStation()~=false then return c end
    end
    c.target=recent; c.unlocked={}
    local array=mgr:GetUnlockedSystemicCompanions()
    array:ForEach(function(_,entry)
      local name=G.text(entry:get()); local id=G.item_id(name)
      if id then c.unlocked[id]=name end
    end)
    return c
  end)
end
function G.companion_dispatch(raw,enable)
  return safe(function()
    local mgr=companion_manager()
    if not mgr or not G.item_id(raw) or type(enable)~='boolean' then return false end
    local f=G.text(mgr:GetForcedCompanionName())
    if not f or (f~='' and f:lower()~='none') or mgr:AreSystemicCompanionsDisabled()~=false then return false end
    mgr:SetSystemicCompanionBP(raw,enable)
    return true
  end)==true
end
function G.creature_state(st)
  return safe(function()
    if not valid(st) then return nil end
    local uid=st:GetCreatureUID()
    local species=G.item_id(st:GetTypeID())
    if type(uid)~='number' or uid~=math.floor(uid) or uid<=0 or uid>=2147483648 or not species or st:IsCreatureCaptured()~=true then return nil end
    return {uid=uid,type=species,sanctuary=st:IsInSanctuary(),ready=st:GetIsByproductReady(),cooldown=st:IsByproductOnCooldown()}
  end)
end
function G.creature_from_actor(actor)
  return safe(function()
    if not valid(actor) or not actor:IsA(StaticFindObject('/Script/Phoenix.Creature_Character')) then return nil end
    local managers=FindAllOf('CreatureManager')
    if not managers or #managers~=1 or not valid(managers[1]) then return nil end
    return G.creature_state(managers[1]:BP_GetCreatureStateByActor(actor))
  end)
end
-- Explicit native interaction only with a configured, uniquely resolved nearby NPC.
function G.begin_conversation(cfg,recent)
  return safe(function()
    if not recent or not cfg[recent] then return false end
    local p=G.player()
    if not valid(p) or p:IsDead()~=false or p:InCombatMode()~=false or p.CharacterMovement.MovementMode~=1 then return false end
    local st=p:GetCharacterStateInfo()
    if not valid(st) or st:IsAsleep()~=false then return false end
    local cc=p.ConversationComponent
    if not valid(cc) then return false end
    local cur=cc:GetCurrentConversation()
    if valid(cur) and valid(cur.CurrentConversation) then return false end
    local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    local pp=pos(p); local target=nil
    if not map then return false end
    for _,npc in ipairs(FindAllOf('Biped_Character') or {}) do
      if G.npc_id(npc)==recent and npc:IsDead()==false and npc:GetFullName():match(' (%S+)%.PersistentLevel%.')==map then
        local np=pos(npc)
        if (pp.x-np.x)^2+(pp.y-np.y)^2+(pp.z-np.z)^2<=300^2 then
          if target then return false end
          target=npc
        end
      end
    end
    if not valid(target) then return false end
    return cc:BeginInteraction(target)==true
  end)==true
end
function G.meal_context(ability,context)
  return safe(function()
    if not valid(ability) or not valid(context) or not G.same_player(context:GetSelfActor()) or not G.same_player(context:GetOwner()) then return nil end
    return {id=context:GetFullName(),length=ability:GetLength(),ratio=context:GetCurrentTimeRatio()}
  end)
end
function G.nearby_stations(log)
  local p=G.player()
  if not valid(p) then return end
  local pp=pos(p); local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
  if not map then return end
  local found={}
  for _,o in ipairs(FindAllOf('Station') or {}) do
    safe(function()
      if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return end
      local v=pos(o); local d=(pp.x-v.x)^2+(pp.y-v.y)^2+(pp.z-v.z)^2
      if d>1500^2 then return end
      local sc=o:GetStationComponent()
      if not valid(sc) then return end
      found[#found+1]={distance=d,name=o:GetFullName(),bed=sc:IsABed(),mesh=G.text(sc:GetMeshName()),v=v}
    end)
  end
  table.sort(found,function(a,b) return a.distance<b.distance end)
  for i=1,math.min(#found,15) do
    local f=found[i]
    log(string.format('STATION bed=%s distance=%.1fm mesh=%s x=%.1f y=%.1f z=%.1f %s',tostring(f.bed),math.sqrt(f.distance)/100,f.mesh or '?',f.v.x,f.v.y,f.v.z,f.name))
  end
end
local function landmark_data(o,map)
  return safe(function()
    if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map or o:GetAvailable()~=true then return nil end
    local id=G.item_id(o.LocationIdName)
    if not id then return nil end
    return {id=id,map=map,pos=pos(o),available=true}
  end)
end
function G.landmarks(map)
  local byid,duplicate={},{}
  for _,o in ipairs(FindAllOf('FastTravelLocation') or {}) do
    local l=landmark_data(o,map)
    if l then
      if byid[l.id] then duplicate[l.id]=true end
      byid[l.id]=l
    end
  end
  local list={}
  for k,l in pairs(byid) do if not duplicate[k] then list[#list+1]=l end end
  table.sort(list,function(a,b) return a.id<b.id end)
  return list
end
function G.landmark(map,id)
  local match=nil
  for _,o in ipairs(FindAllOf('FastTravelLocation') or {}) do
    local l=landmark_data(o,map)
    if l and l.id==id then
      if match then return nil end
      match=l
    end
  end
  return match
end
-- Common guard for explicit, non-combat native interactions.
local function free_player(stationary)
  local ctl=G.controlled()
  if not ctl or ctl.travel~='foot' then return nil end
  local p=ctl.player
  if p:IsDead()~=false or p:InCombatMode()~=false or p:GetIsOnAMountOrInTransition()~=false or p.CharacterMovement.MovementMode~=1 then return nil end
  if ctl.controller:IsMoveInputIgnored()~=false then return nil end
  local st=p:GetCharacterStateInfo()
  if not valid(st) or st:IsAsleep()~=false then return nil end
  local cc=p.ConversationComponent
  if not valid(cc) then return nil end
  local cur=cc:GetCurrentConversation()
  if valid(cur) and valid(cur.CurrentConversation) then return nil end
  if stationary then
    local v=p:GetVelocity()
    if v.X^2+v.Y^2+v.Z^2>25^2 then return nil end
  end
  return p
end
-- Explicit sanctuary work request. Never spawn, summon or change animal state.
function G.care_job_targets()
  return safe(function()
    local p=free_player(false)
    local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    if not valid(p) or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(gs) or gs:IsGamePaused(p)~=false then return {} end
    local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not map then return {} end
    local rows={}; local a=pos(p); local yaw=p:K2_GetActorRotation().Yaw
    local actors=FindAllOf('Creature_Character') or {}
    if #actors>2048 then return rows end
    for _,o in ipairs(actors) do
      safe(function()
        if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return end
        local b=pos(o); local d=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)/100
        if d>25 then return end
        local v=G.creature_from_actor(o)
        if v and v.sanctuary==true then
          local angle=type(yaw)=='number' and (math.deg(math.atan(b.y-a.y,b.x-a.x))-yaw+180)%360-180 or nil
          rows[#rows+1]={uid=tostring(v.uid),species=v.type,sanctuary=true,distance=d,angle=angle}
        end
      end)
    end
    return rows
  end) or {}
end
-- Explicitly requested route: do not replace a tracked mission or player's own waypoint.
function G.field_route(map,id)
  return safe(function()
    local player=free_player(false)
    if not player or player:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return false end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return false end
    local managers=FindAllOf('PathNavigationManager')
    if not managers or #managers~=1 or not valid(managers[1]) or managers[1].PathTargetType~=0 then return false end
    local target=nil
    for _,o in ipairs(FindAllOf('FastTravelLocation') or {}) do
      local l=landmark_data(o,map)
      if l and l.id==id then if target then return false end; target=o end
    end
    if not valid(target) then return false end
    local mgr=managers[1]
    if mgr.PathTargetType~=0 then return false end
    mgr:SetStaticPathTarget(target:K2_GetActorLocation())
    return mgr.PathTargetType==1
  end)==true
end
local guide_popup=nil
function G.reset_guide() guide_popup=nil end
function G.show_guide(title,body)
  return safe(function()
    if valid(guide_popup) and guide_popup.bPopupClosedEventSent~=true then return 'busy' end
    guide_popup=nil
    if not free_player(false) then return 'unsafe' end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or ui:IsPopupReady()~=true then return 'unsafe' end
    local popup=ui:ShowOkPopup(title,body,true,true,nil,0,true,0)
    if not valid(popup) then return 'unavailable' end
    guide_popup=popup
    return 'shown'
  end) or 'unavailable'
end
local function meal_station(p,cfg)
  local pp=pos(p); local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
  if not map then return nil end
  local best,bestd
  for _,o in ipairs(FindAllOf('Station') or {}) do
    safe(function()
      if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return end
      local sc=o:GetStationComponent()
      if not valid(sc) or sc:IsStationActive()~=true then return end
      local kind=(cfg.food_stations or {})[o:GetFullName()]
      local prop=sc:GetPropType()
      if not kind then kind=(cfg.food_station_types or {})[prop] end
      if kind~='small' and kind~='large' then return end
      local v=pos(o)
      local d=(pp.x-v.x)^2+(pp.y-v.y)^2+(pp.z-v.z)^2
      -- A table can be long: use a real station connection when exposed.
      local connection=safe(function()
        local index=sc:GetClosestConnection(p)
        if type(index)~='number' or index<0 or index>=sc:GetNumConnections() then return nil end
        local tr=sc:GetConnectionStartTransform(index)
        local at=tr.Translation
        return (pp.x-at.X)^2+(pp.y-at.Y)^2+(pp.z-at.Z)^2
      end)
      if type(connection)=='number' and connection==connection then d=math.min(d,connection) end
      if d<=250^2 and (not bestd or d<bestd) then bestd=d; best={kind=kind,name=o:GetFullName()} end
    end)
  end
  return best
end
function G.food_station(cfg)
  return safe(function()
    local p=free_player(true)
    if p then return meal_station(p,cfg) end
  end)
end
function G.start_meal(cfg,selected)
  return safe(function()
    local p=free_player(true)
    if not p or not selected then return false end
    local current=meal_station(p,cfg)
    if not current or current.kind~=selected.kind or current.name~=selected.name then return false end
    local comp=p.AblAbilityComponent
    if not valid(comp) or comp:IsPlayingAbility()~=false then return false end
    local suffix=current.kind=='large' and 'Large' or 'Small'
    local name='ABL_EatFood'..suffix
    local cls=StaticFindObject('/Game/Pawn/Student/Abilities/Interactions/PartialBody/'..name..'.'..name..'_C')
    local lib=StaticFindObject('/Script/AbleCore.Default__AblAbilityBlueprintLibrary')
    if not valid(cls) or not valid(lib) then return false end
    local ability=lib:GetAbilityObjectFromClass(cls)
    if not valid(ability) then return false end
    local context=lib:CreateAbilityContext(ability,comp,p,p)
    if not valid(context) or not G.same_player(context:GetSelfActor()) or comp:CanActivateAbility(context)~=10 then return false end
    local result=comp:ActivateAbility(context)
    return result==10 or result==7
  end)==true
end
-- Read the native count of the actual item/holder/variation from the callback.
function G.inventory_view(character,item,holder,variation,stolen)
  return safe(function()
    if not G.is_player_id(character) or type(stolen)~='boolean' then return nil end
    local id=G.item_id(item); local h=G.text(holder); local v=G.text(variation); local who=G.item_id(character)
    if not id or not h or not v or not who then return nil end
    local lib=StaticFindObject('/Script/Phoenix.Default__InventoryManagerInterface')
    if not valid(lib) then return nil end
    local count=lib:GetCount(character,item,0,stolen and 1 or 2,holder,variation)
    if type(count)~='number' or count~=math.floor(count) or count<0 then return nil end
    return {key=who..'|'..id..'|'..h..'|'..v..'|'..tostring(stolen),item=id,count=count,holder=h,variation=v}
  end)
end
function G.currency_matches(cfg,item,holder,variation)
  local c=cfg.currency
  return type(c)=='table' and type(c.item)=='string' and type(c.holder)=='string' and type(c.variation)=='string' and
    G.item_id(item)==c.item:lower() and G.text(holder)==c.holder and G.text(variation)==c.variation
end
function G.wallet(cfg)
  return safe(function()
    local c=cfg.currency
    local p=G.player()
    if type(c)~='table' or not valid(p) or not G.currency_matches(cfg,FName(c.item),FName(c.holder),FName(c.variation)) then return nil end
    local v=G.inventory_view(p:GetCharacterID(),FName(c.item),FName(c.holder),FName(c.variation),false)
    return v and v.count or nil
  end)
end
-- Never guess currency IDs or the engine enum for a reward. Author must
-- verify both on the installed game version before enabling this path.
function G.wage_view(cfg)
  return safe(function()
    local player=free_player(true); local c=cfg.currency; local reason=cfg.wage_reward_reason
    if not player or type(c)~='table' or type(reason)~='number' or reason~=math.floor(reason) or reason<0 or reason>255 or reason==20 or reason==21 or reason==22 then return nil end
    if type(c.item)~='string' or type(c.holder)~='string' or type(c.variation)~='string' then return nil end
    local ui=FindFirstOf('UIManager'); if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return nil end
    local st=player:GetCharacterStateInfo(); if not valid(st) or st:IsDueling()~=false then return nil end
    local character=player:GetCharacterID(); local item,holder,variation=FName(c.item),FName(c.holder),FName(c.variation)
    if not G.currency_matches(cfg,item,holder,variation) then return nil end
    local v=G.inventory_view(character,item,holder,variation,false); local id=G.identity()
    if not v or not id then return nil end
    v.actor=player:GetFullName(); v.profile=id.house..':'..id.name; v.reason=reason
    return v
  end)
end
function G.wage_preflight(cfg,expected,amount)
  return safe(function()
    if not expected or type(amount)~='number' or amount~=math.floor(amount) or amount<1 or amount>150 then return false end
    local v=G.wage_view(cfg); local p=G.player()
    if not v or not valid(p) or p:GetFullName()~=v.actor or v.actor~=expected.actor or v.profile~=expected.profile or v.key~=expected.key or v.count~=expected.count or v.reason~=expected.reason then return false end
    local lib=StaticFindObject('/Script/Phoenix.Default__InventoryManagerInterface')
    if not valid(lib) then return false end
    local c=cfg.currency
    return lib:CanAddItem(p:GetCharacterID(),FName(c.item),FName(c.holder),FName(c.variation),amount)==amount
  end)==true
end
function G.wage_credit(cfg,expected,amount)
  return safe(function()
    if not expected or type(amount)~='number' or amount~=math.floor(amount) or amount<1 or amount>150 then return nil end
    local v=G.wage_view(cfg); local p=G.player()
    if not v or not valid(p) or p:GetFullName()~=v.actor or v.actor~=expected.actor or v.profile~=expected.profile or v.key~=expected.key or v.count~=expected.count or v.reason~=expected.reason then return nil end
    local lib=StaticFindObject('/Script/Phoenix.Default__InventoryManagerInterface')
    if not valid(lib) then return nil end
    local character=p:GetCharacterID(); local c=cfg.currency
    local item,holder,variation=FName(c.item),FName(c.holder),FName(c.variation)
    if lib:CanAddItem(character,item,holder,variation,amount)~=amount then return nil end
    lib:AdjustCount(character,item,amount,v.reason,holder,variation,false,false,FName('None'),false,false,false)
    local after=G.wage_view(cfg)
    if after and after.actor==v.actor and after.profile==v.profile and after.key==v.key then return after.count end
  end)
end
function G.food_matches(cfg,item,holder,variation)
  local id=G.item_id(item)
  local entry=id and type(cfg.food_items)=='table' and cfg.food_items[id]
  return type(entry)=='table' and type(entry.holder)=='string' and type(entry.variation)=='string' and G.text(holder)==entry.holder and G.text(variation)==entry.variation
end
function G.use_food(cfg)
  return safe(function()
    local player=free_player(true)
    if not player or type(cfg.food_items)~='table' then return false end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return false end
    local comp=player.AblAbilityComponent
    if not valid(comp) or comp:IsPlayingAbility()~=false then return false end
    local lib=StaticFindObject('/Script/Phoenix.Default__InventoryManagerInterface')
    if not valid(lib) then return false end
    local id=cfg.preferred_food
    if type(id)~='string' or not id:match('^[%w_:%-%.]+$') then return false end
    local e=cfg.food_items[id]
    if type(e)~='table' or type(e.holder)~='string' or type(e.variation)~='string' then return false end
    local item,holder,variation=FName(id),FName(e.holder),FName(e.variation)
    if not G.food_matches(cfg,item,holder,variation) or G.currency_matches(cfg,item,holder,variation) then return false end
    local character=player:GetCharacterID()
    local before=G.inventory_view(character,item,holder,variation,false)
    if not before or before.count<1 then return false end
    return lib:UseItemByName(character,item,variation)==true
  end)==true
end
-- Player-owned utility spell evidence, not synthetic reveal or invisibility.
local function utility_player()
  local ctl=G.controlled()
  if not ctl or ctl.travel~='foot' or not valid(ctl.player) then return nil end
  local p=ctl.player; local st=p:GetCharacterStateInfo()
  local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
  if p:IsDead()~=false or p:InCombatMode()~=false or not valid(st) or st:IsAsleep()~=false or st:IsDueling()~=false or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(gs) or gs:IsGamePaused(p)~=false then return nil end
  local cc=p.ConversationComponent
  if not valid(cc) then return nil end
  local cur=cc:GetCurrentConversation()
  if valid(cur) and valid(cur.CurrentConversation) then return nil end
  return p,ctl
end
function G.revelio_view(obj,c)
  return safe(function()
    if not c then return nil end
    local p=G.player()
    if not valid(p) then return nil end
    local cls=StaticFindObject('/Script/Phoenix.RevelioSpellTool')
    if not valid(cls) then return nil end
    local tool=nil
    if obj~=nil then
      if not valid(obj) or not obj:IsA(cls) or G.item_id(G.spell(obj))~='revelio' then return nil end
      tool=obj
    else
      for _,o in ipairs(FindAllOf('RevelioSpellTool') or {}) do
        if valid(o) and o:IsA(cls) and G.item_id(G.spell(o))=='revelio' then
          if tool then return nil end; tool=o
        end
      end
    end
    if not valid(tool) then return nil end
    local name=p:GetFullName(); local map=name:match(' (%S+)%.PersistentLevel%.')
    if not map or tool:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    return {actor=name,map=map,tool=tool:GetFullName(),clock=c,wall=os.time(),outer=tool:GetCurrentOuterRadius(),scale=tool.BaseRangeScale,started=tool:IsStarted_K2(),stopped=tool:IsStopped(),safe=utility_player()~=nil}
  end)
end
function G.revelio_scale(expected,value)
  return safe(function()
    if type(value)~='number' or value~=value or value<1 or value>1.3 then return nil end
    local v=G.revelio_view(nil,G.clock())
    if not v or not expected or v.actor~=expected.actor or v.map~=expected.map or v.tool~=expected.tool or type(v.scale)~='number' or type(expected.scale)~='number' or math.abs(v.scale-expected.scale)>=0.0001 then return nil end
    if value>v.scale and (v.safe~=true or v.started~=false or v.stopped~=true) then return nil end
    local tool
    for _,o in ipairs(FindAllOf('RevelioSpellTool') or {}) do
      if valid(o) and o:GetFullName()==v.tool and G.item_id(G.spell(o))=='revelio' then
        if tool then return nil end; tool=o
      end
    end
    if not valid(tool) or math.abs(tool.BaseRangeScale-expected.scale)>=0.0001 then return nil end
    tool.BaseRangeScale=value
    return tool.BaseRangeScale
  end)
end
function G.disillusionment_view(snap)
  return safe(function()
    if not snap or snap.travel~='foot' or snap.onfoot~=true then return nil end
    local p,ctl=utility_player()
    if not valid(p) or p:GetFullName()~=snap.actor or not valid(ctl.controller) or ctl.controller:IsMoveInputIgnored()~=false then return nil end
    local cls=StaticFindObject('/Script/Phoenix.Default__DisillusionmentComponent')
    if not valid(cls) then return nil end
    return {actor=snap.actor,map=snap.map,clock=snap.clock,wall=snap.wall,pos=snap.pos,safe=true,disillusioned=cls:IsActorDisillusioned(p),cloak=cls:IsActorDisillusionedByCloak(p)}
  end)
end
-- Only a unique player-owned native Lumos tool and its own light component.
function G.lumos_view(c,want_light)
  return safe(function()
    local ctl=G.controlled(); if not ctl or ctl.travel~='foot' or not c then return nil end
    local p=ctl.player; local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not map or p:IsDead()~=false then return nil end
    local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(gs) or gs:IsGamePaused(p)~=false then return nil end
    local tool
    for _,o in ipairs(FindAllOf('LumosSpellTool') or {}) do
      if valid(o) and G.owner_is_player(o) then if tool then return nil end; tool=o end
    end
    if not valid(tool) then return nil end
    local ember=tool:GetLumosActor(); if not valid(ember) or ember:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    local st=p:GetCharacterStateInfo(); if not valid(st) then return nil end
    local active=tool:IsLumosActive()
    local v={actor=p:GetFullName(),map=map,tool=tool:GetFullName(),ember=ember:GetFullName(),active=active,clock=c,wall=os.time(),safe=p:InCombatMode()==false and st:IsAsleep()==false and st:IsDueling()==false and valid(ctl.controller) and ctl.controller:IsMoveInputIgnored()==false}
    if not want_light then return v end
    safe(function()
      local cls=StaticFindObject('/Script/Engine.PointLightComponent'); if not valid(cls) then return end
      local components=ember:GetComponentsByClass(cls); local light,count=nil,0
      components:ForEach(function(_,entry) local comp=entry:get(); if valid(comp) then light=comp; count=count+1 end end)
      if count==1 and valid(light:GetOwner()) and light:GetOwner():GetFullName()==v.ember then
        v.component=light:GetFullName(); v.radius=light.AttenuationRadius
      end
    end)
    return v
  end)
end
function G.lumos_radius(expected,radius)
  return safe(function()
    local c=G.clock(); local v=G.lumos_view(c,true)
    if not v or not expected or v.actor~=expected.actor or v.tool~=expected.tool or v.ember~=expected.ember or v.component~=expected.component or v.map~=expected.map or type(v.radius)~='number' or type(expected.radius)~='number' or math.abs(v.radius-expected.radius)>=0.05 or type(radius)~='number' or radius~=radius or radius<50 or radius>10000 then return nil end
    if radius>v.radius and (v.active~=true or v.safe~=true) then return nil end
    local component
    for _,light in ipairs(FindAllOf('PointLightComponent') or {}) do
      if valid(light) and light:GetFullName()==v.component and valid(light:GetOwner()) and light:GetOwner():GetFullName()==v.ember then
        if component then return nil end; component=light
      end
    end
    if not valid(component) or math.abs(component.AttenuationRadius-v.radius)>=0.05 then return nil end
    component:SetAttenuationRadius(radius)
    return component.AttenuationRadius
  end)
end
function G.repair_view(info,c)
  return safe(function()
    if not c or not valid(info) then return nil end
    local actor=info.Actor
    local player=G.player()
    if not valid(actor) or not valid(player) or G.same_player(actor) then return nil end
    local name=actor:GetFullName()
    local map=name:match(' (%S+)%.PersistentLevel%.')
    if not map or player:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    local a,b=pos(actor),pos(player)
    if (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2>3000^2 then return nil end
    local h1,h2=0,0
    for i=1,#name do h1=(h1*131+name:byte(i))%2147483647; h2=(h2*257+name:byte(i))%2147483629 end
    local result={key=h1..':'..h2,actor=name,map=map,player=player:GetFullName(),day=c.day,stamp=c.stamp,wall=os.time(),broken=info:IsInNeedOfRepair(),repairable=info:IsRepairable(),repairing=info:IsRepairing()}
    safe(function()
      local cls=StaticFindObject('/Script/Phoenix.Base_Character')
      if not valid(cls) or actor:IsA(cls) or result.broken~=true or result.repairable~=true or result.repairing~=false or info:CanBeRepaired()~=true then return end
      local h=0; for i=1,#map do h=(h*131+map:byte(i))%2147483647 end
      result.job_map='map'..h
    end)
    return result
  end)
end
local function repair_job_row(info,c,p)
  local v=G.repair_view(info,c)
  if not v or v.broken~=true or v.repairable~=true or v.repairing~=false or not valid(info.Actor) or info:CanBeRepaired()~=true then return nil end
  local cls=StaticFindObject('/Script/Phoenix.Base_Character')
  if not valid(cls) or info.Actor:IsA(cls) then return nil end
  local a,b=pos(p),pos(info.Actor); v.distance=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)/100
  local rot=p:K2_GetActorRotation()
  if type(rot.Yaw)=='number' then v.angle=(math.deg(math.atan(b.y-a.y,b.x-a.x))-rot.Yaw+180)%360-180 end
  local h=0; for i=1,#v.map do h=(h*131+v.map:byte(i))%2147483647 end
  v.map_key='map'..h
  return v
end
function G.repair_job_targets(c)
  return safe(function()
    local p=free_player(false); local ui=FindFirstOf('UIManager')
    if not p or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return {} end
    local rows={}; local list=FindAllOf('ObjectStateInfo') or {}
    -- Explicit scan only. If world enumeration is too large, refuse rather than guess.
    if #list>12000 then return rows end
    for _,info in ipairs(list) do
      local row=safe(function() return repair_job_row(info,c,p) end)
      if row then rows[#rows+1]=row end
    end
    return rows
  end) or {}
end
function G.repair_job_route(c,job)
  return safe(function()
    local p=free_player(false); local ui=FindFirstOf('UIManager'); local managers=FindAllOf('PathNavigationManager') or {}
    if not p or not job or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or #managers~=1 or not valid(managers[1]) or managers[1].PathTargetType~=0 then return false end
    local target; local list=FindAllOf('ObjectStateInfo') or {}; if #list>12000 then return false end
    for _,info in ipairs(list) do
      local row=safe(function() return repair_job_row(info,c,p) end)
      if row and row.key==job.target and row.map_key==job.map and row.distance>=3 and row.distance<=30 then
        if target then return false end; target=info.Actor
      end
    end
    if not valid(target) or managers[1].PathTargetType~=0 then return false end
    managers[1]:SetStaticPathTarget(target:K2_GetActorLocation())
    return managers[1].PathTargetType==1
  end)==true
end
function G.repair_component_view(comp,c)
  return safe(function()
    if not valid(comp) then return nil end
    local actor=comp:GetOwner()
    local lib=StaticFindObject('/Script/Phoenix.Default__ObjectStateManager')
    if not valid(actor) or not valid(lib) then return nil end
    return G.repair_view(lib:GetObjectStateInfo(actor),c)
  end)
end
function G.sale_view(item)
  return safe(function()
    return G.inventory_view(item.CharacterID,item.ItemName,item.HolderID,item.Variation,item.Stolen)
  end)
end
function G.flight_telemetry()
  return safe(function()
    local ctl=G.controlled()
    if not ctl or ctl.travel~='broom' or ctl.controller:IsMoveInputIgnored()~=false then return nil end
    local broom=ctl.pawn
    local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    local ui=FindFirstOf('UIManager')
    if not valid(gs) or gs:IsGamePaused(broom)~=false or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or broom:IsForceLanding()~=false then return nil end
    local meter,max=broom:GetBoostMeterAmount(),broom:GetMaxBoostMeter()
    if type(meter)~='number' or type(max)~='number' or meter~=meter or max~=max or max<=0 or meter<0 or meter>max*1.01 then return nil end
    local velocity=broom:GetVelocity()
    local speed=math.sqrt(velocity.X^2+velocity.Y^2+velocity.Z^2)
    if speed~=speed or speed>10000 then return nil end
    local boost,hover=broom:IsInBoost(),broom:IsInHoverMode()
    if type(boost)~='boolean' or type(hover)~='boolean' then return nil end
    return {speed_cm=math.floor(speed+0.5),boost_permille=math.floor(math.min(1,meter/max)*1000+0.5),boost=boost,hover=hover}
  end)
end
function G.course_snapshot(snap)
  return safe(function()
    local ctl=G.controlled()
    if not snap or not ctl or ctl.travel~='broom' or not snap.flight or ctl.pawn:GetFullName()~=snap.flight.actor or ctl.player:GetFullName()~=snap.actor or not G.flight_telemetry() then return nil end
    local p=ctl.player
    if p:IsDead()~=false or p:InCombatMode()~=false then return nil end
    local rotation=ctl.pawn:K2_GetActorRotation()
    snap.yaw=rotation.Yaw
    return snap
  end)
end
function G.travel_snapshot(snap)
  return safe(function()
    if not snap then return nil end
    if snap.travel=='broom' then return G.course_snapshot(snap) end
    if snap.travel=='mount' then
      local ctl=G.controlled()
      if not Mount.mode(snap) or not ctl or ctl.travel~='mount' or not Mount.same(snap,ctl) or ctl.mount.movement~=snap.mount.movement or ctl.player:GetFullName()~=snap.actor or ctl.pawn:GetFullName():match(' (%S+)%.PersistentLevel%.')~=snap.map then return nil end
      local p=ctl.player; local st=p:GetCharacterStateInfo()
      local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics'); local ui=FindFirstOf('UIManager')
      if p:IsDead()~=false or p:InCombatMode()~=false or not valid(st) or st:IsAsleep()~=false or st:IsDueling()~=false or ctl.controller:IsMoveInputIgnored()~=false or not valid(gs) or gs:IsGamePaused(p)~=false or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return nil end
      snap.yaw=ctl.pawn:K2_GetActorRotation().Yaw; snap.mount_safe=true
      return snap
    end
    if snap.travel~='foot' or snap.onfoot~=true then return nil end
    local p=free_player(false)
    if not p or p:GetFullName()~=snap.actor then return nil end
    local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    local ui=FindFirstOf('UIManager')
    if not valid(gs) or gs:IsGamePaused(p)~=false or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return nil end
    snap.yaw=p:K2_GetActorRotation().Yaw
    return snap
  end)
end
-- Read actual scheduled entities for known nearby NPCs. No prediction of consent.
local function npc_station(o,map,assigned)
  return safe(function()
    if not valid(o) then return nil end
    local sc
    if assigned then sc=o:GetActiveStation() else sc=o:GetCurrentStation() end
    if not valid(sc) or sc:IsStationActive()~=true then return nil end
    local owner=sc:GetOwner()
    if not valid(owner) or owner:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    if sc:IsABed()==true then return 'bed' end
    if sc:IsAChair()==true then return 'chair' end
    if sc:IsABookShelf()==true then return 'bookshelf' end
    local prop=sc:GetPropType()
    if prop==23 or prop==24 or prop==25 then return 'dining' end
    return 'other'
  end)
end
function G.nearby_npcs(s,known,cfg)
  local p=G.player()
  if not valid(p) or not s or not s.map then return {} end
  local managers=FindAllOf('PopulationManager') or {}
  local mgr=#managers==1 and managers[1] or nil
  local rows={}
  for _,npc in ipairs(FindAllOf('Biped_Character') or {}) do
    local row=safe(function()
      local id=G.npc_id(npc)
      if not id or not (known[id] or (cfg.npc_labels or {})[id]) or npc:IsDead()~=false or npc:GetFullName():match(' (%S+)%.PersistentLevel%.')~=s.map then return nil end
      local v=pos(npc)
      local d=math.sqrt((s.pos.x-v.x)^2+(s.pos.y-v.y)^2+(s.pos.z-v.z)^2)/100
      if d>100 then return nil end
      local row={id=id,map=s.map,distance=d,combat=safe(function() return npc:InCombatMode() end),
        sleeping=safe(function() local st=npc:GetCharacterStateInfo(); if valid(st) then return st:IsAsleep() end end)}
      row.station=npc_station(npc,s.map,false)
      if valid(mgr) then
        local se=safe(function() return mgr:GetScheduledEntityFromActor(npc,false) end)
        if valid(se) and safe(function() return se:IsEnabled()==true and se:CurrentlyInFlesh()==true and se:GetFlesh():GetFullName()==npc:GetFullName() end) then
          row.transit=safe(function() return se:IsInTransit() end)
          row.interacting=safe(function() return se:IsInPlayerInteraction() end)
          row.waiting=safe(function() return se:IsWaitingForStation() end)
          row.station=row.station or npc_station(se,s.map,false)
          row.goal_station=npc_station(se,s.map,true)
        end
      end
      return row
    end)
    if row then rows[#rows+1]=row end
  end
  return rows
end
-- Resolve the actual live actor again at dispatch; never route to cached coordinates
-- or claim that a moving NPC will remain at that spot.
function G.npc_route(map,id)
  return safe(function()
    local player=free_player(false)
    if not player or type(map)~='string' or type(id)~='string' or player:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return false end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return false end
    local managers=FindAllOf('PathNavigationManager') or {}
    if #managers~=1 or not valid(managers[1]) or managers[1].PathTargetType~=0 then return false end
    local target
    for _,npc in ipairs(FindAllOf('Biped_Character') or {}) do
      if G.npc_id(npc)==id and npc:GetFullName():match(' (%S+)%.PersistentLevel%.')==map then
        if target then return false end
        target=npc
      end
    end
    if not valid(target) or target:IsDead()~=false or target:InCombatMode()~=false then return false end
    local state=target:GetCharacterStateInfo()
    if not valid(state) or state:IsAsleep()~=false then return false end
    local a,b=pos(player),pos(target)
    local d=(a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
    if not (d>=300^2 and d<=10000^2) then return false end
    local population=FindAllOf('PopulationManager') or {}
    if #population~=1 or not valid(population[1]) then return false end
    local se=population[1]:GetScheduledEntityFromActor(target,false)
    if not valid(se) or se:IsEnabled()~=true or se:CurrentlyInFlesh()~=true or not valid(se:GetFlesh()) or se:GetFlesh():GetFullName()~=target:GetFullName() then return false end
    if se:IsInPlayerInteraction()~=false or se:IsInTransit()~=false or se:IsWaitingForStation()~=false then return false end
    local mgr=managers[1]
    if mgr.PathTargetType~=0 then return false end
    mgr:SetStaticPathTarget(target:K2_GetActorLocation())
    return mgr.PathTargetType==1
  end)==true
end
function G.greet_npc(id)
  return safe(function()
    local player=free_player(true)
    if not player then return false end
    local map=player:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not map then return false end
    local pp=pos(player)
    local target=nil
    for _,npc in ipairs(FindAllOf('Biped_Character') or {}) do
      if G.npc_id(npc)==id and npc:GetFullName():match(' (%S+)%.PersistentLevel%.')==map then
        if target then return false end
        target=npc
      end
    end
    if not valid(target) or target:IsDead()~=false or target:InCombatMode()~=false then return false end
    local st=target:GetCharacterStateInfo()
    if not valid(st) or st:IsAsleep()~=false then return false end
    local p=pos(target)
    if (p.x-pp.x)^2+(p.y-pp.y)^2+(p.z-pp.z)^2>300^2 then return false end
    local managers=FindAllOf('PopulationManager') or {}
    if #managers~=1 or not valid(managers[1]) then return false end
    local se=managers[1]:GetScheduledEntityFromActor(target,false)
    if not valid(se) or se:IsEnabled()~=true or se:CurrentlyInFlesh()~=true or se:GetFlesh():GetFullName()~=target:GetFullName() or se:IsInTransit()~=false or se:IsInPlayerInteraction()~=false or se:IsWaitingForStation()~=false then return false end
    local reason=se:GetSocialReasoning()
    if not valid(reason) or not valid(reason:GetReasonerPawn()) or reason:GetReasonerPawn():GetFullName()~=target:GetFullName() then return false end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return false end
    return reason:TriggerSoloAction(84,18,player)==true
  end)==true
end
function G.astronomy_context(telescope)
  return safe(function()
    local p=G.player()
    if not valid(p) or not valid(telescope) then return nil end
    local a,b=p:GetFullName(),telescope:GetFullName()
    local map=a:match(' (%S+)%.PersistentLevel%.')
    if not map or b:match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    local x,y=pos(p),pos(telescope)
    if (x.x-y.x)^2+(x.y-y.y)^2+(x.z-y.z)^2>1500^2 then return nil end
    return {player=a,actor=b,map=map}
  end)
end
function G.own_bed()
  return safe(function()
    local p=free_player(true)
    if not p then return nil end
    local list=FindAllOf('StationManager') or {}
    if #list~=1 or not valid(list[1]) then return nil end
    local sc=list[1]:GetClosestPlayerBed()
    if not valid(sc) or sc:IsABed()~=true or sc:IsStationActive()~=true then return nil end
    local o=sc:GetOwner()
    if not valid(o) then return nil end
    local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not map or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    local a,b=pos(p),pos(o)
    if (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2>250^2 then return nil end
    return {actor=o:GetFullName(),player=p:GetFullName(),map=map}
  end)
end
function G.wait_until_morning(minutes,expected)
  return safe(function()
    local bed=G.own_bed()
    if not bed or not expected or bed.actor~=expected.actor or bed.player~=expected.player or bed.map~=expected.map then return false end
    if type(minutes)~='number' or minutes~=math.floor(minutes) or minutes<1 or minutes>660 then return false end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return false end
    -- Unreal FTimespan: 10,000,000 ticks per second. No direct Scheduler writes.
    ui:AdvanceTime({Ticks=minutes*60*10000000})
    return true
  end)==true
end
function G.event_location(o)
  return safe(function()
    local p=G.player()
    if not valid(p) or not valid(o) then return nil end
    local id=G.item_id(o:GetLocatorName()); local actor=o:GetFullName()
    local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not id or not map or actor:match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    local a,b=pos(p),pos(o)
    local d=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)/100
    if d~=d or d>500 then return nil end
    return {id=id,actor=actor,player=p:GetFullName(),map=map,distance=d}
  end)
end
function G.event_end_identity(o)
  return safe(function()
    if not valid(o) then return nil end
    local id=G.item_id(o:GetLocatorName())
    if id then return {id=id,actor=o:GetFullName()} end
  end)
end
function G.event_locations()
  local rows={}
  for _,o in ipairs(FindAllOf('WorldEventLocationActor') or {}) do
    local v=G.event_location(o); if v then rows[#rows+1]=v end
  end
  return rows
end
function G.event_route(expected)
  return safe(function()
    local player=free_player(false)
    local ui=FindFirstOf('UIManager'); local managers=FindAllOf('PathNavigationManager') or {}
    if not player or not expected or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or #managers~=1 or not valid(managers[1]) or managers[1].PathTargetType~=0 then return false end
    local target=nil
    for _,o in ipairs(FindAllOf('WorldEventLocationActor') or {}) do
      local v=G.event_location(o)
      if v and v.id==expected.id then
        if target or v.actor~=expected.actor or v.player~=expected.player or v.map~=expected.map or v.distance<5 or v.distance>200 then return false end
        target=o
      end
    end
    if not valid(target) or managers[1].PathTargetType~=0 then return false end
    managers[1]:SetStaticPathTarget(target:K2_GetActorLocation())
    return managers[1].PathTargetType==1
  end)==true
end
function G.world_event_context(o)
  return safe(function()
    local p=G.player()
    if not valid(p) or not valid(o) then return nil end
    local id=G.item_id(o:GetLocatorName())
    local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    if not id or not map or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    local a,b=pos(p),pos(o)
    if (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2>2500^2 then return nil end
    return {id=id,actor=o:GetFullName(),player=p:GetFullName(),map=map}
  end)
end
function G.dialogue_asset(npc,entry)
  return safe(function()
    if type(entry)~='table' or type(entry.path)~='string' or not entry.path:match('^/Game/') or not G.item_id(entry.id) then return nil end
    local p=free_player(true)
    if not p then return nil end
    local map=p:GetFullName():match(' (%S+)%.PersistentLevel%.')
    local pp=pos(p); local target=nil
    if not map then return nil end
    for _,o in ipairs(FindAllOf('Biped_Character') or {}) do
      if G.npc_id(o)==npc and o:IsDead()==false and o:InCombatMode()==false and o:GetFullName():match(' (%S+)%.PersistentLevel%.')==map then
        local v=pos(o)
        if (pp.x-v.x)^2+(pp.y-v.y)^2+(pp.z-v.z)^2<=300^2 then
          if target then return nil end
          target=o
        end
      end
    end
    if not valid(target) then return nil end
    local st=target:GetCharacterStateInfo()
    if not valid(st) or st:IsAsleep()~=false then return nil end
    local asset=StaticFindObject(entry.path)
    local class=StaticFindObject('/Script/Phoenix.StoryGraph_Conversation')
    if not valid(asset) or not valid(class) or not asset:IsA(class) then return nil end
    return {key=asset:GetFullName(),id=entry.id,path=entry.path,npc=npc,target=target:GetFullName(),actor=p:GetFullName(),map=map}
  end)
end
-- A Creator Kit conversation must already exist in the native DB. Register
-- only a dedicated authored ID on an explicitly permitted actor with NO other
-- conversation entries, never replacing a story option or starting speech.
local function native_conversation_target(v)
  return safe(function()
    local p=free_player(false)
    if not valid(p) or p:GetFullName()~=v.actor then return nil end
    local ready=G.current_dialogue()
    if not ready or ready.active~=false or ready.ready~=true then return nil end
    local target
    for _,o in ipairs(FindAllOf('Biped_Character') or {}) do
      if valid(o) and G.npc_id(o)==v.npc and o:GetFullName()==v.target then
        if target then return nil end; target=o
      end
    end
    if not valid(target) or target:IsDead()~=false or target:InCombatMode()~=false then return nil end
    local a,b=pos(p),pos(target)
    if (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2>300^2 then return nil end
    return target
  end)
end
local function native_conversation_entries(target)
  return safe(function()
    local db=StaticFindObject('/Script/Phoenix.Default__UI_DB_Library')
    if not valid(db) then return nil end
    local out={}
    local present=db:TargetHasConversationEntries(target:GetCharacterID(),target,out)
    if type(present)~='boolean' or type(out.MissionInteraction)~='boolean' then return nil end
    return {present=present,mission=out.MissionInteraction}
  end)
end
function G.native_conversation_candidate(cfg,attempted)
  return safe(function()
    local entries=cfg.native_conversation_entries or {}
    local ids={}; for npc in pairs(entries) do ids[#ids+1]=npc end; table.sort(ids)
    local candidate
    for _,npc in ipairs(ids) do
      local spec=entries[npc]
      if type(spec)=='table' and spec.dedicated_npc==true and spec.db_registered==true and type(spec.id)=='string' and spec.id:lower():match('^lh_[%w_]+$') then
        local v=G.dialogue_asset(npc,spec)
        if v and not attempted[v.key] and v.key==spec.asset then
          local target=native_conversation_target(v); local state=target and native_conversation_entries(target)
          if state and state.present==false and state.mission==false then
            if candidate then return nil end
            candidate=v
          end
        end
      end
    end
    return candidate
  end)
end
function G.register_native_conversation(v)
  return safe(function()
    if type(v.id)~='string' or not v.id:lower():match('^lh_[%w_]+$') then return false end
    local verified=G.dialogue_asset(v.npc,v)
    if not verified or verified.key~=v.key or verified.target~=v.target then return false end
    local target=native_conversation_target(v)
    local before=target and native_conversation_entries(target)
    if not before or before.present~=false or before.mission~=false then return false end
    local p=G.player()
    if not valid(p) or not valid(p.ConversationComponent) then return false end
    -- EConversationType.Standard = 5 in the historical SDK.
    p.ConversationComponent:RegisterConversationNoCallbacksBP(target:GetCharacterID(),v.id,5)
    local after=native_conversation_entries(target)
    return after and after.present==true and after.mission==false
  end)==true
end
function G.start_dialogue_asset(npc,asset)
  return safe(function()
    local verified=G.dialogue_asset(npc,asset)
    if not verified or verified.key~=asset.key then return false end
    local p=free_player(true)
    if not valid(p) or not valid(p.ConversationComponent) then return false end
    local o=StaticFindObject(asset.path)
    return p.ConversationComponent:StartConversationWithAssetBP(npc,asset.id,o)==true
  end)==true
end
function G.native_quest_view(entry)
  return safe(function()
    if type(entry)~='table' or type(entry.mission)~='string' or not entry.mission:lower():match('^lh_[%w_]+$') or entry.authored~=true or type(entry.step)~='string' then return nil end
    local mgr=StaticFindObject('/Script/Phoenix.Default__MissionManager')
    if not valid(mgr) then return nil end
    local status=mgr:GetMissionStatusBP(FName(entry.mission))
    local step=G.text(mgr:GetMissionStepBP(FName(entry.mission)))
    local complete=mgr:GetMissionStepCompletedBP(FName(entry.mission),entry.step)
    if type(status)~='number' or type(complete)~='boolean' then return nil end
    return {active=status==2,step=step,complete=complete,status=status}
  end)
end
local function native_request_stats(entry)
  if type(entry)~='table' or entry.authored~=true or type(entry.request)~='string' or type(entry.result)~='string' or not entry.request:lower():match('^lh_[%w_]+$') or not entry.result:lower():match('^lh_[%w_]+$') or entry.request:lower()==entry.result:lower() then return nil end
  local mgr=StaticFindObject('/Script/Phoenix.Default__StatsManager')
  if not valid(mgr) then return nil end
  local req,res=FName(entry.request),FName(entry.result)
  if mgr:StatExists(req)~=true or mgr:StatExists(res)~=true then return nil end
  return mgr,req,res
end
function G.native_quest_request_view(entry)
  return safe(function()
    local v=G.native_quest_view(entry)
    if not v or v.active~=true or v.complete~=false or v.step~=entry.step then return nil end
    local mgr,req,res=native_request_stats(entry)
    if not mgr then return nil end
    local a,b=mgr:ReadStat(req),mgr:ReadStat(res)
    if type(a)~='number' or type(b)~='number' then return nil end
    v.request=a; v.result=b
    return v
  end)
end
function G.native_quest_request_claim(entry)
  return safe(function()
    local ready=G.current_dialogue()
    if not ready or ready.ready~=true then return false end
    local v=G.native_quest_request_view(entry)
    if not v or v.request~=1 or v.result~=0 then return false end
    local mgr,req,res=native_request_stats(entry)
    if not mgr or mgr:ReadStat(req)~=1 or mgr:ReadStat(res)~=0 then return false end
    mgr:SetStat(res,3)
    return mgr:ReadStat(res)==3 and mgr:ReadStat(req)==1
  end)==true
end
function G.native_quest_request_finish(entry,result)
  return safe(function()
    if result~=1 and result~=2 then return false end
    local v=G.native_quest_request_view(entry)
    if not v or v.request~=1 or v.result~=3 then return false end
    local mgr,req,res=native_request_stats(entry)
    if not mgr or mgr:ReadStat(req)~=1 or mgr:ReadStat(res)~=3 then return false end
    mgr:SetStat(res,result)
    return mgr:ReadStat(res)==result
  end)==true
end
function G.native_quest_complete(entry)
  return safe(function()
    local v=G.native_quest_view(entry)
    local dialog=G.current_dialogue()
    if not dialog or dialog.ready~=true or not v or v.active~=true or v.step~=entry.step or v.complete~=false then return false end
    local mgr=StaticFindObject('/Script/Phoenix.Default__MissionManager')
    if not valid(mgr) then return false end
    mgr:CompleteBlueprintConditionBP(FName(entry.mission),entry.step)
    local after=G.native_quest_view(entry)
    return after and after.complete==true
  end)==true
end
function G.current_dialogue()
  return safe(function()
    local p=G.player()
    if not valid(p) or not valid(p.ConversationComponent) then return nil end
    local state=p.ConversationComponent:GetCurrentConversation()
    local actor=p:GetFullName(); local map=actor:match(' (%S+)%.PersistentLevel%.')
    if not map then return nil end
    if not valid(state) or not valid(state.CurrentConversation) then
      local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
      return {active=false,actor=actor,map=map,ready=valid(ui) and ui:IsAsyncScreenLoadInProgress()==false and valid(gs) and gs:IsGamePaused(p)==false and free_player(false)~=nil}
    end
    return {active=true,asset=state.CurrentConversation:GetFullName(),actor=actor,map=map}
  end)
end
-- Read native station membership; works only when the actual actor exposes this API.
-- Do not infer use from distance alone or enable third-party map edits.
local function current_station(o)
  return safe(function()
    if not valid(o) then return nil end
    local sc=o:GetCurrentStation()
    if valid(sc) and sc:IsStationActive()==true then return sc end
  end)
end
-- Only configured, nearby, loaded station components. No constructed query structs.
-- Read the actual own-bed station even while movement controls are disabled by sleep.
function G.sleep_view(snap)
  return safe(function()
    if not snap or snap.travel~='foot' or snap.asleep~=true or snap.combat~=false then return nil end
    local p=G.player(); if not valid(p) or p:GetFullName()~=snap.actor or p:IsDead()~=false then return nil end
    local sc=p:GetCurrentStation(); local mgr=FindAllOf('StationManager') or {}
    if not valid(sc) or sc:IsABed()~=true or sc:IsStationActive()~=true or #mgr~=1 or not valid(mgr[1]) then return nil end
    local own=mgr[1]:GetClosestPlayerBed(); local st=p:GetCharacterStateInfo()
    if not valid(own) or own:GetFullName()~=sc:GetFullName() or not valid(st) or st:IsAsleep()~=true then return nil end
    local o=sc:GetOwner(); if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=snap.map then return nil end
    return {actor=snap.actor,map=snap.map,key=sc:GetFullName(),clock=snap.clock,wall=snap.wall,own=true,asleep=true,combat=false}
  end)
end
-- One bounded healing request after a newly committed, physically observed
-- own-bed sleep. Never change max health, remove effects or refill resources.
function G.sleep_recover(snap)
  local attempted=false; local before,after,amount
  local ok=pcall(function()
    local v=G.sleep_view(snap); local p=G.player()
    if not v or not valid(p) or p:GetFullName()~=v.actor or p:InCombatMode()~=false then return end
    local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics'); local st=p:GetCharacterStateInfo()
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(gs) or gs:IsGamePaused(p)~=false or not valid(st) or st:IsDueling()~=false then return end
    before=p:GetHealth(); local max=st:GetMaxHealth()
    if type(before)~='number' or type(max)~='number' or before~=before or max~=max or before<=0 or max<=0 or before>=max or max>10000000 then return end
    amount=math.min(max-before,max*0.1)
    if amount<0.01 then return end
    attempted=true; p:AdjustHealth(amount,true)
    local current=G.player()
    if valid(current) and current:GetFullName()==v.actor then after=current:GetHealth() end
  end)
  if ok and attempted and type(after)=='number' and after==after and after>before and after-before<=amount+0.01 then return {healed=after-before,attempted=true} end
  return {attempted=attempted}
end
function G.furniture_view()
  return safe(function()
    local ctl=G.controlled()
    if not ctl or ctl.travel~='foot' or ctl.player:IsDead()~=false then return nil end
    local q=ctl.player
    local actor=q:GetFullName()
    local map=actor:match(' (%S+)%.PersistentLevel%.')
    if not map then return nil end
    local sc=q:GetCurrentStation()
    local st=q:GetCharacterStateInfo()
    if not valid(st) then return nil end
    return {actor=actor,map=map,key=valid(sc) and sc:GetFullName() or false,asleep=st:IsAsleep()}
  end)
end
-- Unknown UE4SS array shape is not proof of vacancy.
local function vacant_station(sc)
  return safe(function()
    local users={}; sc:GetStationUsers(users)
    local list=users.outStationUsers
    local count=0
    if type(list)=='table' then for _ in pairs(list) do count=count+1 end
    elseif type(list)=='userdata' then list:ForEach(function() count=count+1 end)
    else return false end
    return count==0
  end)==true
end
local function furniture_selection(cfg,player,expected)
  local v=G.furniture_view()
  if not v or v.key~=false then return nil end
  local Furniture=require('lh_furniture')
  local pp=pos(player)
  local rows={}
  local own=G.own_bed()
  for _,o in ipairs(FindAllOf('Station') or {}) do
    safe(function()
      if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=v.map then return end
      local sc=o:GetStationComponent()
      if not valid(sc) or sc:IsStationActive()~=true then return end
      local prop=sc:GetPropType()
      local library=({[4]=true,[5]=true,[54]=true,[60]=true})[prop]==true
      local dining=({[18]=true,[23]=true,[24]=true,[25]=true,[61]=true,[62]=true})[prop]==true
      local actions=cfg.player_station_actions or {}
      local entry=Furniture.action((cfg.furniture_actions or {})[o:GetFullName()],
        {bed=sc:IsABed(),own=own and own.actor==o:GetFullName() or false,chair=safe(function() return sc:IsAChair() end),sit=safe(function() return sc:WillParticipateInSit() end),library=library,dining=dining,study_action=actions.study,meal_action=actions.meal},cfg.experimental_auto_furniture)
      if not entry then return end
      local kind=entry.kind
      local idx=sc:GetClosestConnection(player)
      if type(idx)~='number' or idx~=math.floor(idx) or idx<0 or idx>=sc:GetNumConnections() then return end
      local tr=sc:GetConnectionStartTransform(idx)
      local at=tr.Translation
      local d=(pp.x-at.X)^2+(pp.y-at.Y)^2+(pp.z-at.Z)^2
      if d>200^2 or not vacant_station(sc) then return end
      rows[#rows+1]={actor=v.actor,map=v.map,key=sc:GetFullName(),name=o:GetFullName(),kind=kind,action=entry.action,index=idx,distance=math.sqrt(d)}
    end)
  end
  -- Revalidate the same unique nearest target rather than silently switching stations.
  local selected=Furniture.choose(rows)
  if expected and (not selected or selected.key~=expected.key or selected.index~=expected.index or selected.action~=expected.action or selected.kind~=expected.kind or selected.name~=expected.name) then return nil end
  return selected
end
function G.furniture_select(cfg)
  return safe(function()
    local player=free_player(true)
    if player then return furniture_selection(cfg,player) end
  end)
end
-- Native UI_DB_Library returns the actual choices for this station. Do not
-- unlock a station without the exact authored action and existing callout.
local function station_native_option(sc,p,expected)
  return safe(function()
    local db=StaticFindObject('/Script/Phoenix.Default__UI_DB_Library')
    local enums=StaticFindObject('/Script/Phoenix.Default__SocialEnumsBlueprintLibrary')
    if not valid(db) or not valid(enums) then return false end
    local action=G.item_id(enums:GetSocialActionTypeNameFromID(expected.action))
    if not action then return false end
    local out={}
    if db:GetSocialActionChoicesBP(out,sc,p)~=true then return false end
    local list=out.StationQueryData; local matches=0
    local function inspect(entry)
      if type(entry)=='userdata' then entry=safe(function() return entry:get() end) or entry end
      if entry and entry.StationValid==true and entry.ConnectionIndex==expected.index and G.item_id(entry.SocialAction)==action then matches=matches+1 end
    end
    if type(list)=='table' then for _,entry in pairs(list) do inspect(entry) end
    elseif type(list)=='userdata' then list:ForEach(function(_,entry) inspect(entry) end)
    else return false end
    return matches==1
  end)==true
end
function G.station_prompt_read(expected)
  return safe(function()
    local player=G.player()
    if not valid(player) or player:GetFullName()~=expected.actor then return nil end
    local found
    for _,o in ipairs(FindAllOf('Station') or {}) do
      if valid(o) and o:GetFullName()==expected.name and o:GetFullName():match(' (%S+)%.PersistentLevel%.')==expected.map then
        local sc=o:GetStationComponent()
        if not valid(sc) or sc:GetFullName()~=expected.key or found then return nil end
        found=sc
      end
    end
    if not valid(found) then return nil end
    local a,b=pos(player),found:GetConnectionStartTransform(expected.index).Translation
    local near=(a.x-b.X)^2+(a.y-b.Y)^2+(a.z-b.Z)^2<=300^2
    return {actor=expected.actor,map=expected.map,key=expected.key,name=expected.name,kind=expected.kind,action=expected.action,index=expected.index,callout=found:GetInteractionText(),permission=found.PIP,vacant=vacant_station(found),near=near},found
  end)
end
function G.station_prompt_select(cfg)
  return safe(function()
    local p=free_player(false)
    local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    if not valid(p) or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(gs) or gs:IsGamePaused(p)~=false then return nil end
    local allow=cfg.native_station_prompts or {}
    if not next(allow) then return nil end
    local t=furniture_selection(cfg,p)
    local spec=t and allow[t.name]
    if type(spec)~='table' or type(spec.callout)~='number' or spec.callout~=math.floor(spec.callout) or (spec.permission~=0 and spec.permission~=1) or t.action~=spec.action then return nil end
    local v=G.station_prompt_read(t)
    if not v or v.callout~=spec.callout or v.permission~=spec.permission or v.vacant~=true or v.near~=true then return nil end
    for _,o in ipairs(FindAllOf('Station') or {}) do
      if valid(o) and o:GetFullName()==t.name then
        local sc=o:GetStationComponent()
        if valid(sc) and sc:GetFullName()==t.key and sc:IsStationActive()==true and station_native_option(sc,p,t) then v.option=true; return v end
      end
    end
  end)
end
function G.station_prompt_write(expected,value)
  return safe(function()
    local v=G.station_prompt_read(expected)
    if not v or v.permission~=expected.permission or v.callout~=expected.callout or v.vacant~=true or (value~=0 and value~=1 and value~=3) then return nil end
    local p=G.player()
    for _,o in ipairs(FindAllOf('Station') or {}) do
      if valid(o) and o:GetFullName()==expected.name then
        local sc=o:GetStationComponent()
        if not valid(sc) or sc:GetFullName()~=expected.key or sc.PIP~=expected.permission then return nil end
        if value==3 and (not free_player(false) or sc:IsStationActive()~=true or v.near~=true or not station_native_option(sc,p,expected)) then return nil end
        sc.PIP=value
        return sc.PIP
      end
    end
  end)
end
local function furniture_ui_ready()
  local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics'); local player=G.player()
  return valid(ui) and ui:IsAsyncScreenLoadInProgress()==false and valid(gs) and valid(player) and gs:IsGamePaused(player)==false
end
local function furniture_dispatch(player,station,desired,action,index)
  local db=StaticFindObject('/Script/Phoenix.Default__UI_DB_Library')
  local enums=StaticFindObject('/Script/Phoenix.Default__SocialEnumsBlueprintLibrary')
  if not valid(db) or not valid(enums) then return false end
  local name=enums:GetSocialActionTypeNameFromID(action)
  if not G.item_id(name) then return false end
  return db:ChooseStationQueryDataBP(player,station,desired,name,index)==true
end
function G.furniture_enter(cfg,expected)
  return safe(function()
    local player=free_player(true)
    if not player or not furniture_ui_ready() then return false end
    local comp=player.AblAbilityComponent
    if not valid(comp) or comp:IsPlayingAbility()~=false then return false end
    local t=furniture_selection(cfg,player,expected)
    if not t or t.actor~=expected.actor or t.map~=expected.map then return false end
    for _,o in ipairs(FindAllOf('Station') or {}) do
      if valid(o) and o:GetFullName()==t.name then
        local sc=o:GetStationComponent()
        if valid(sc) and sc:GetFullName()==t.key and sc:IsStationActive()==true and vacant_station(sc) then
          return furniture_dispatch(player,sc,5,t.action,t.index)
        end
      end
    end
    return false
  end)==true
end
function G.furniture_leave(expected)
  return safe(function()
    local v=G.furniture_view()
    local player=G.player()
    if not v or not player or v.actor~=expected.actor or v.map~=expected.map or v.key~=expected.key or player:InCombatMode()~=false or not furniture_ui_ready() then return false end
    local sc=player:GetCurrentStation()
    if not valid(sc) or sc:GetFullName()~=expected.key then return false end
    return furniture_dispatch(player,sc,7,expected.action,expected.index)
  end)==true
end
function G.station_context(p,s)
  return safe(function()
    local sc=current_station(p)
    if not valid(sc) then return nil end
    local owner=sc:GetOwner()
    if not valid(owner) or owner:GetFullName():match(' (%S+)%.PersistentLevel%.')~=s.map then return nil end
    local kinds={[4]='library',[5]='library',[54]='library',[60]='library',[23]='dining',[24]='dining',[25]='dining',[18]='dining',[61]='dining',[62]='dining',[1]='lounge',[2]='lounge',[7]='lounge',[8]='lounge',[11]='lounge',[12]='lounge',[13]='lounge',[14]='lounge',[19]='lounge',[20]='lounge',[26]='lounge',[31]='lounge',[44]='lounge',[45]='lounge'}
    local kind=kinds[sc:GetPropType()]
    if not kind then return nil end
    local out={key=sc:GetFullName(),kind=kind}
    if s.companion then
      local mgr=companion_manager()
      if valid(mgr) and mgr:HasPrimaryFollowingCompanion()==true then
        local npc=mgr:GetPrimaryCompanionPawn()
        if G.npc_id(npc)==s.companion.id and npc:InCombatMode()==false then
          local other=current_station(npc)
          if not valid(other) then
            local pm=FindAllOf('PopulationManager') or {}
            if #pm==1 and valid(pm[1]) then
              local se=pm[1]:GetScheduledEntityFromActor(npc,false)
              if valid(se) then other=current_station(se) end
            end
          end
          if valid(other) then
            local st=npc:GetCharacterStateInfo()
            local other_owner=other:GetOwner()
            local a,b=pos(p),pos(npc)
            if valid(st) and st:IsAsleep()==false and valid(other_owner) and other_owner:GetFullName()==owner:GetFullName() and kinds[other:GetPropType()]==kind and a and b and (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2<=350^2 then
              out.partner=s.companion.id; out.partner_key=other:GetFullName()
            end
          end
        end
      end
    end
    return out
  end)
end
-- Observe a naturally occupied station during a specific player-planned meeting.
-- No follower assignment, teleport, schedule edits or assumption of consent.
-- Shared classification uses the same native prop IDs as station_context.
local function activity_station_kind(sc)
  local kinds={[4]='library',[5]='library',[54]='library',[60]='library',[23]='dining',[24]='dining',[25]='dining',[18]='dining',[61]='dining',[62]='dining',[1]='lounge',[2]='lounge',[7]='lounge',[8]='lounge',[11]='lounge',[12]='lounge',[13]='lounge',[14]='lounge',[19]='lounge',[20]='lounge',[26]='lounge',[31]='lounge',[44]='lounge',[45]='lounge'}
  return kinds[sc:GetPropType()]
end
local function activity_student(id,map)
  local actor
  for _,o in ipairs(FindAllOf('Biped_Character') or {}) do
    if G.npc_id(o)==id and o:GetFullName():match(' (%S+)%.PersistentLevel%.')==map then
      if actor then return nil end; actor=o
    end
  end
  if not valid(actor) or actor:IsDead()~=false or actor:InCombatMode()~=false then return nil end
  local st=actor:GetCharacterStateInfo()
  if not valid(st) or st:IsAsleep()~=false then return nil end
  local pm=FindAllOf('PopulationManager') or {}
  if #pm~=1 or not valid(pm[1]) then return nil end
  local se=pm[1]:GetScheduledEntityFromActor(actor,false)
  if not valid(se) or se:IsStudent()~=true or se:IsHobo()~=false or se:IsGhost()~=false or se:IsEnabled()~=true or se:CurrentlyInFlesh()~=true or not valid(se:GetFlesh()) or se:GetFlesh():GetFullName()~=actor:GetFullName() then return nil end
  return actor,se
end
function G.npc_activity_view(id,map)
  return safe(function()
    local o,se=activity_student(id,map)
    if not valid(o) or not valid(se) then return nil end
    local sc=current_station(o)
    if not valid(sc) then sc=current_station(se) end
    return {actor=o:GetFullName(),entity=se:GetFullName(),map=map,key=valid(sc) and sc:GetFullName() or false,transit=se:IsInTransit(),waiting=se:IsWaitingForStation()}
  end)
end
-- Auto-discover real sitting stations; no world coordinates or assumed NPC IDs.
function G.npc_leisure_entries(s,cfg,plan)
  return safe(function()
    if not s or not s.clock then return {} end
    local player=G.player()
    if not valid(player) or player:GetFullName()~=s.actor then return {} end
    local player_sc=current_station(player)
    local c=s.clock; local start,finish
    local window=not plan and require('lh_npc_activities').window(c,cfg)
    local activity=plan and plan.activity or window and window.activity
    local kinds={relax='lounge',study='library',meal='dining'}
    local action=(cfg.npc_auto_station_actions or {})[activity]
    if type(action)~='number' or action~=math.floor(action) or action<1 or action>1000 or not kinds[activity] then return {} end
    if plan then
      if not s.station or s.station.kind~=kinds[activity] or not valid(player_sc) or player_sc:GetFullName()~=s.station.key then return {} end
      start,finish=plan.start,plan.finish
    elseif not free_player(false) or valid(player_sc) then return {} end
    if window then start,finish=window.start,window.finish end
    if not start then return {} end
    local ids={}; for id,allowed in pairs(cfg.npc_activity_students or {}) do if allowed==true and type(id)=='string' and (not plan or plan.npc==id) then ids[#ids+1]=id end end
    table.sort(ids)
    local stations=FindAllOf('Station') or {}; local out={}
    for i=1,math.min(8,#ids) do
      local npc=ids[i]; local o,se=activity_student(npc,s.map)
      if valid(o) and valid(se) and se:IsInTransit()==false and se:IsWaitingForStation()==false and se:IsInPlayerInteraction()==false and not valid(current_station(o)) and not valid(se:GetActiveStation()) then
        local np=pos(o); local pp=s.pos
        if (np.x-pp.x)^2+(np.y-pp.y)^2+(np.z-pp.z)^2<=3000^2 then
          local choices={}
          for _,station in ipairs(stations) do
            safe(function()
              if not valid(station) or station:GetFullName():match(' (%S+)%.PersistentLevel%.')~=s.map then return end
              local sc=station:GetStationComponent()
              if not valid(sc) or sc:IsStationActive()~=true or sc:IsABed()~=false or activity_station_kind(sc)~=kinds[activity] or (valid(player_sc) and sc:GetFullName()==player_sc:GetFullName()) then return end
              if activity=='relax' and (sc:IsAChair()~=true or sc:WillParticipateInSit()~=true) then return end
              if activity=='study' and sc:IsABookShelf()~=true then return end
              local idx=sc:GetClosestConnection(o)
              if type(idx)~='number' or idx~=math.floor(idx) or idx<0 or idx>=sc:GetNumConnections() or idx>30 then return end
              local tr=sc:GetConnectionStartTransform(idx); local at=tr.Translation
              local d=(np.x-at.X)^2+(np.y-at.Y)^2+(np.z-at.Z)^2
              local pd=(pp.x-at.X)^2+(pp.y-at.Y)^2+(pp.z-at.Z)^2
              if d<=2500^2 and pd<=(plan and 350^2 or 3000^2) and vacant_station(sc) then choices[#choices+1]={station=station:GetFullName(),connection=idx,d=d} end
            end)
          end
          table.sort(choices,function(a,b) if a.d~=b.d then return a.d<b.d end return a.station<b.station end)
          for j=1,math.min(3,#choices) do
            local x=choices[j]; local hash=0; for k=1,#x.station do hash=(hash*131+x.station:byte(k))%2147483647 end
            out[#out+1]={id='auto_'..activity..':'..hash..':'..i,npc=npc,activity=activity,start=start,finish=finish,station=x.station,action=action,connection=x.connection,duration=cfg.npc_leisure_duration,speed=cfg.npc_leisure_speed,auto=true,player_station=plan and s.station.key or nil}
          end
        end
      end
    end
    return out
  end) or {}
end
local function activity_prepare(s,e)
  if not s or not e or s.travel~='foot' or s.combat~=false or s.asleep~=false then return nil end
  local p=G.player(); local ctl=G.controlled()
  if not valid(p) or not ctl or ctl.travel~='foot' or p:GetFullName()~=s.actor or p:IsDead()~=false or p:InCombatMode()~=false then return nil end
  local ui=FindFirstOf('UIManager'); local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
  if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or not valid(gs) or gs:IsGamePaused(p)~=false then return nil end
  local st=p:GetCharacterStateInfo(); local cc=p.ConversationComponent
  if not valid(st) or st:IsAsleep()~=false or st:IsDueling()~=false or not valid(cc) then return nil end
  local conv=cc:GetCurrentConversation()
  if valid(conv) and valid(conv.CurrentConversation) then return nil end
  local comp=G.companion_context(nil,false)
  if not comp or comp.forced~=false or comp.any~=false or comp.disabled~=false then return nil end
  local player_sc=current_station(p)
  if e.player_station then
    if not valid(player_sc) or player_sc:GetFullName()~=e.player_station or not s.station or s.station.key~=e.player_station then return nil end
  elseif not free_player(false) or valid(player_sc) then return nil end
  local o,se=activity_student(e.npc,s.map)
  if not valid(o) or not valid(se) or se:IsInPlayerInteraction()~=false or se:IsInTransit()~=false or se:IsWaitingForStation()~=false then return nil end
  if valid(current_station(o)) or valid(current_station(se)) or valid(se:GetActiveStation()) then return nil end
  local ok_out,minutes_out={},{}; se:GetMinutesToUpcomingActivity(ok_out,minutes_out)
  if ok_out.ActivityIsValid~=true or type(minutes_out.MinutesToUpcomingActivity)~='number' or minutes_out.MinutesToUpcomingActivity<60 then return nil end
  local target
  for _,station in ipairs(FindAllOf('Station') or {}) do
    if valid(station) and station:GetFullName()==e.station and station:GetFullName():match(' (%S+)%.PersistentLevel%.')==s.map then
      if target then return nil end; target=station
    end
  end
  if not valid(target) then return nil end
  local sc=target:GetStationComponent()
  local kinds={study='library',meal='dining',relax='lounge'}
  if not valid(sc) or sc:IsStationActive()~=true or sc:IsABed()~=false or activity_station_kind(sc)~=kinds[e.activity] or e.connection<0 or e.connection>=sc:GetNumConnections() then return nil end
  if valid(player_sc) and player_sc:GetFullName()==sc:GetFullName() then return nil end
  if not vacant_station(sc) then return nil end
  local tr=sc:GetConnectionStartTransform(e.connection); local at=tr.Translation
  local a,b=pos(p),pos(o)
  local function d(v) return (v.x-at.X)^2+(v.y-at.Y)^2+(v.z-at.Z)^2 end
  if d(a)>(e.player_station and 350^2 or 3000^2) or d(b)>2500^2 or (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2>3000^2 then return nil end
  local enums=StaticFindObject('/Script/Phoenix.Default__SocialEnumsBlueprintLibrary')
  if not valid(enums) then return nil end
  local action=enums:GetSocialActionTypeNameFromID(e.action)
  if not G.item_id(action) then return nil end
  return {actor=o:GetFullName(),entity=se:GetFullName(),key=sc:GetFullName(),map=s.map},se,target,action
end
function G.npc_activity_preflight(s,e)
  return safe(function() local v=activity_prepare(s,e); return v end)
end
function G.npc_activity_dispatch(s,e,expected)
  return safe(function()
    local v,se,target,action=activity_prepare(s,e)
    if not v or not expected or v.actor~=expected.actor or v.entity~=expected.entity or v.key~=expected.key or v.map~=expected.map then return false end
    -- No scheduling override or task removal; native finite-duration request.
    return se:PerformTask_MoveToStation(target,action,true,e.speed,e.connection,e.duration)==true
  end)==true
end
function G.station_meeting(s,id,expected_station)
  return safe(function()
    if not s or not s.station or not id or s.station.partner or s.travel~='foot' or s.combat~=false or s.asleep~=false then return nil end
    local p=G.player()
    if not valid(p) or p:GetFullName()~=s.actor then return nil end
    local sc=current_station(p)
    if not valid(sc) or sc:GetFullName()~=s.station.key then return nil end
    local owner=sc:GetOwner()
    if not valid(owner) then return nil end
    local candidates=FindAllOf('Biped_Character') or {}
    local match
    for _,actor in ipairs(candidates) do
      if G.npc_id(actor)==id and valid(actor) and actor:GetFullName():match(' (%S+)%.PersistentLevel%.')==s.map then
        if match then return nil end
        match=actor
      end
    end
    if not valid(match) or match:IsDead()~=false or match:InCombatMode()~=false then return nil end
    local st=match:GetCharacterStateInfo()
    if not valid(st) or st:IsAsleep()~=false then return nil end
    local a,b=pos(p),pos(match)
    if not a or not b or (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2>350^2 then return nil end
    local other=current_station(match)
    if not valid(other) then
      local pm=FindAllOf('PopulationManager') or {}
      if #pm==1 and valid(pm[1]) then
        local se=pm[1]:GetScheduledEntityFromActor(match,false)
        if valid(se) then other=current_station(se) end
      end
    end
    if not valid(other) then return nil end
    local other_owner=other:GetOwner()
    if not valid(other_owner) or (other_owner:GetFullName()~=owner:GetFullName() and (not expected_station or other:GetFullName()~=expected_station)) then return nil end
    local kinds={[4]='library',[5]='library',[54]='library',[60]='library',[23]='dining',[24]='dining',[25]='dining',[18]='dining',[61]='dining',[62]='dining',[1]='lounge',[2]='lounge',[7]='lounge',[8]='lounge',[11]='lounge',[12]='lounge',[13]='lounge',[14]='lounge',[19]='lounge',[20]='lounge',[26]='lounge',[31]='lounge',[44]='lounge',[45]='lounge'}
    if kinds[other:GetPropType()]~=s.station.kind then return nil end
    return {id=id,key=other:GetFullName()}
  end)
end
function G.gamepad_chord(keys)
  return safe(function()
    local ctl=G.controlled()
    if not ctl or ctl.travel~='foot' or not free_player(false) then return nil end
    local ui=FindFirstOf('UIManager')
    if not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false or ui:IsPopupReady()~=true then return nil end
    local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    if not valid(gs) or gs:IsGamePaused(ctl.pawn)~=false then return nil end
    local a,b=keys[1],keys[2]
    -- FKey is an InputCore struct containing an FName. Read-only engine input query.
    local function held(name)
      local key={KeyName=FName(name)}
      if ctl.controller:IsInputKeyDown(key)==false then return 0 end
      if ctl.controller:IsInputKeyDown(key)~=true then return nil end
      return ctl.controller:GetInputKeyTimeDown(key)
    end
    local x,y=held(a),held(b)
    if type(x)~='number' or type(y)~='number' then return nil end
    return {a=x,b=y}
  end)
end
-- Verified teaching station configured by exact native NPC ID and station name.
function G.teacher_view(snap,lesson,cfg)
  return safe(function()
    if not snap or not lesson or not cfg or not cfg.school then return nil end
    local sub=lesson[3]; local entry=(cfg.teachers or {})[sub]
    if type(entry)~='table' or type(entry.npc)~='string' or type(entry.station)~='string' or not require('lh_classwork').in_room(snap,sub,cfg.school) then return nil end
    local p=free_player(false); local ui=FindFirstOf('UIManager'); if not p or p:GetFullName()~=snap.actor or not valid(ui) or ui:IsAsyncScreenLoadInProgress()~=false then return nil end
    local target
    for _,o in ipairs(FindAllOf('Biped_Character') or {}) do
      if G.npc_id(o)==entry.npc and o:GetFullName():match(' (%S+)%.PersistentLevel%.')==snap.map then
        if target then return nil end; target=o
      end
    end
    if not valid(target) or target:IsDead()~=false or target:InCombatMode()~=false then return nil end
    local st=target:GetCharacterStateInfo(); if not valid(st) or st:IsAsleep()~=false then return nil end
    local a,b=pos(p),pos(target); local d=(a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
    if d>1200^2 then return nil end
    local sc=target:GetCurrentStation(); if not valid(sc) or sc:IsStationActive()~=true or sc:GetFullName()~=entry.station then return nil end
    local o=sc:GetOwner(); if not valid(o) or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=snap.map then return nil end
    local pm=FindAllOf('PopulationManager') or {}; if #pm~=1 or not valid(pm[1]) then return nil end
    local se=pm[1]:GetScheduledEntityFromActor(target,false)
    if not valid(se) or se:IsEnabled()~=true or se:CurrentlyInFlesh()~=true or not valid(se:GetFlesh()) or se:GetFlesh():GetFullName()~=target:GetFullName() or se:IsInTransit()~=false or se:IsWaitingForStation()~=false or se:IsInPlayerInteraction()~=false then return nil end
    return {actor=snap.actor,map=snap.map,teacher=target:GetFullName(),npc=entry.npc,station=entry.station,subject=sub,clock=snap.clock,wall=snap.wall,distance=math.sqrt(d)/100}
  end)
end
function G.room_context(map)
  return safe(function()
    local systems=FindAllOf('MapSubSystem') or {}
    if #systems~=1 or not valid(systems[1]) then return nil end
    local region=systems[1]:GetCurrentPlayerRegionInfo()
    if not region then return nil end
    local name=G.text(region.RegionName)
    local inner=region.InnerLevelRegion
    if not name or not valid(inner) or inner:GetFullName():match(' (%S+)%.PersistentLevel%.')~=map then return nil end
    -- RegionName must identify an exact classroom; an entire wing is never a match.
    return {name=name,key=inner:GetFullName()}
  end)
end
function G.diagnostic(c,cfg,log)
  local s=G.snapshot(c,cfg)
  if s then
    log(string.format('LOCATION map=%s pawn=%s x=%.1f y=%.1f z=%.1f',s.map,s.actor,s.pos.x,s.pos.y,s.pos.z))
    local room=G.room_context(s.map); if room then log('ROOM name='..room.name..' key='..room.key) end
  else log('Controlled player / map unavailable') end
  if cfg.diagnostics then
    safe(function() G.nearby_stations(log) end)
    safe(function()
      if not s or s.travel~='foot' then return end
      local nearby={}
      for _,o in ipairs(FindAllOf('Biped_Character') or {}) do
        safe(function()
          local id=G.npc_id(o); if not id or o:GetFullName():match(' (%S+)%.PersistentLevel%.')~=s.map then return end
          local p=pos(o); local d=(p.x-s.pos.x)^2+(p.y-s.pos.y)^2+(p.z-s.pos.z)^2
          if d>1500^2 then return end
          local sc=o:GetCurrentStation(); if valid(sc) then nearby[#nearby+1]={id=id,station=sc:GetFullName(),distance=d} end
        end)
      end
      table.sort(nearby,function(a,b) return a.distance<b.distance end)
      for i=1,math.min(20,#nearby) do local r=nearby[i]; log('NPC_STATION npc='..r.id..' station='..r.station..' distance_m='..math.floor(math.sqrt(r.distance)/100)) end
    end)
  end
  for _,class in ipairs(cfg.diagnostic_classes or {}) do
    local list=safe(function() return FindAllOf(class) end) or {}
    log('CLASS '..class..' count='..#list)
    for i=1,math.min(#list,20) do
      local o=list[i]
      local n=safe(function() if valid(o) then return o:GetFullName() end end)
      if n then
        log(n)
        if class=='FastTravelLocation' then
          safe(function()
            local p=pos(o)
            log(string.format('LANDMARK id=%s x=%.1f y=%.1f z=%.1f',G.text(o.LocationIdName) or '?',p.x,p.y,p.z))
          end)
        end
      end
    end
  end
end
return G
