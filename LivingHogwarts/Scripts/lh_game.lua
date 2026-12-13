-- Engine adapter: only samples controlled pawn, actual coordinates and exact configured classes.
local Core=require('lh_core')
local G={}
local helpers
pcall(function() helpers=require('UEHelpers') end)
local function valid(o) return o~=nil and o:IsValid() end
local function safe(f) local ok,v=pcall(f); if ok then return v end end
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
        return {player=pawn,pawn=pawn,controller=pc,travel='mount'}
      end
      return {player=pawn,pawn=pawn,controller=pc,travel='foot'}
    end
    if not valid(broomclass) or not pawn:IsA(broomclass) then return nil end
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
  if cfg.observe_life or cfg.field_trips or cfg.shared_practice or cfg.observe_stations or cfg.npc_life then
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
    if type(req.name)~='string' or not req.name:match('^[%w_]+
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
    return {key=h1..':'..h2,actor=name,map=map,player=player:GetFullName(),day=c.day,stamp=c.stamp,wall=os.time(),broken=info:IsInNeedOfRepair(),repairable=info:IsRepairable(),repairing=info:IsRepairing()}
  end)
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
    return {key=asset:GetFullName(),id=entry.id,path=entry.path}
  end)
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
function G.current_dialogue()
  return safe(function()
    local p=G.player()
    if not valid(p) or not valid(p.ConversationComponent) then return nil end
    local state=p.ConversationComponent:GetCurrentConversation()
    if not valid(state) or not valid(state.CurrentConversation) then return {active=false} end
    return {active=true,asset=state.CurrentConversation:GetFullName()}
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
      local entry=Furniture.action((cfg.furniture_actions or {})[o:GetFullName()],
        {bed=sc:IsABed(),own=own and own.actor==o:GetFullName() or false,chair=safe(function() return sc:IsAChair() end),sit=safe(function() return sc:WillParticipateInSit() end)},cfg.experimental_auto_furniture)
      if not entry then return end
      local kind=entry.kind
      local idx=sc:GetClosestConnection(player)
      if type(idx)~='number' or idx~=math.floor(idx) or idx<0 or idx>=sc:GetNumConnections() then return end
      local tr=sc:GetConnectionStartTransform(idx)
      local at=tr.Translation
      local d=(pp.x-at.X)^2+(pp.y-at.Y)^2+(pp.z-at.Z)^2
      if d>200^2 then return end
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
local function furniture_ui_ready()
  local ui=FindFirstOf('UIManager')
  return valid(ui) and ui:IsAsyncScreenLoadInProgress()==false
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
        if valid(sc) and sc:GetFullName()==t.key and sc:IsStationActive()==true then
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
function G.station_meeting(s,id)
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
    if not valid(other_owner) or other_owner:GetFullName()~=owner:GetFullName() then return nil end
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
  if cfg.diagnostics then safe(function() G.nearby_stations(log) end) end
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
) or type(req.seconds)~='number' or req.seconds~=req.seconds or math.abs(req.seconds)>1.5 or math.abs(req.seconds)<0.05 then return end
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
    return {key=h1..':'..h2,actor=name,map=map,player=player:GetFullName(),day=c.day,stamp=c.stamp,wall=os.time(),broken=info:IsInNeedOfRepair(),repairable=info:IsRepairable(),repairing=info:IsRepairing()}
  end)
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
    return {key=asset:GetFullName(),id=entry.id,path=entry.path}
  end)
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
function G.current_dialogue()
  return safe(function()
    local p=G.player()
    if not valid(p) or not valid(p.ConversationComponent) then return nil end
    local state=p.ConversationComponent:GetCurrentConversation()
    if not valid(state) or not valid(state.CurrentConversation) then return {active=false} end
    return {active=true,asset=state.CurrentConversation:GetFullName()}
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
      local entry=Furniture.action((cfg.furniture_actions or {})[o:GetFullName()],
        {bed=sc:IsABed(),own=own and own.actor==o:GetFullName() or false,chair=safe(function() return sc:IsAChair() end),sit=safe(function() return sc:WillParticipateInSit() end)},cfg.experimental_auto_furniture)
      if not entry then return end
      local kind=entry.kind
      local idx=sc:GetClosestConnection(player)
      if type(idx)~='number' or idx~=math.floor(idx) or idx<0 or idx>=sc:GetNumConnections() then return end
      local tr=sc:GetConnectionStartTransform(idx)
      local at=tr.Translation
      local d=(pp.x-at.X)^2+(pp.y-at.Y)^2+(pp.z-at.Z)^2
      if d>200^2 then return end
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
local function furniture_ui_ready()
  local ui=FindFirstOf('UIManager')
  return valid(ui) and ui:IsAsyncScreenLoadInProgress()==false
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
        if valid(sc) and sc:GetFullName()==t.key and sc:IsStationActive()==true then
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
function G.station_meeting(s,id)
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
    if not valid(other_owner) or other_owner:GetFullName()~=owner:GetFullName() then return nil end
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
  if cfg.diagnostics then safe(function() G.nearby_stations(log) end) end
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
