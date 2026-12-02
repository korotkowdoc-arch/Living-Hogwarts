-- Engine adapter: only samples controlled pawn, actual coordinates and exact configured classes.
local Core=require('lh_core')
local G={}
local helpers
pcall(function() helpers=require('UEHelpers') end)
local function valid(o) return o~=nil and o:IsValid() end
local function safe(f) local ok,v=pcall(f); if ok then return v end end
function G.player()
  return safe(function()
    if not helpers then return nil end
    local pc=helpers:GetPlayerController()
    if not valid(pc) or not valid(pc.Pawn) then return nil end
    local p=pc.Pawn
    if not p:IsA(StaticFindObject('/Script/Phoenix.Biped_Player')) then return nil end
    return p
  end)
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
  local p=G.player()
  if not valid(p) then return nil end
  local actor=p:GetFullName()
  local map=actor:match(' (%S+)%.PersistentLevel%.')
  if not map then return nil end
  local s={clock=c,actor=actor,map=map,pos=pos(p),wall=os.time(),npcs={}}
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
  if type(id)~='string' or not id:match('^[%w_:%-%.]+
  return safe(function()
    if not valid(obj) or G.same_player(obj) or not obj:IsA(StaticFindObject('/Script/Phoenix.Biped_Character')) then return nil end
    local id=G.text(obj:GetCharacterID())
    if not id or not id:match('^[%w_:%-%.]+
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
function G.diagnostic(c,cfg,log)
  local s=G.snapshot(c,cfg)
  if s then log(string.format('LOCATION map=%s pawn=%s x=%.1f y=%.1f z=%.1f',s.map,s.actor,s.pos.x,s.pos.y,s.pos.z))
  else log('Controlled player / map unavailable') end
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
) or #id>75 or id:lower()=='none' or id:lower()=='player0' then return nil end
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
function G.diagnostic(c,cfg,log)
  local s=G.snapshot(c,cfg)
  if s then log(string.format('LOCATION map=%s pawn=%s x=%.1f y=%.1f z=%.1f',s.map,s.actor,s.pos.x,s.pos.y,s.pos.z))
  else log('Controlled player / map unavailable') end
  for _,class in ipairs(cfg.diagnostic_classes or {}) do
    local list=safe(function() return FindAllOf(class) end) or {}
    log('CLASS '..class..' count='..#list)
    for i=1,math.min(#list,20) do
      local o=list[i]
      local n=safe(function() if valid(o) then return o:GetFullName() end end)
      if n then log(n) end
    end
  end
end
return G
) or #id>60 or id:lower()=='none' then return nil end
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
function G.npc_id(obj)
  return safe(function()
    if not valid(obj) or G.same_player(obj) or not obj:IsA(StaticFindObject('/Script/Phoenix.Biped_Character')) then return nil end
    local id=G.text(obj:GetCharacterID())
    if not id or not id:match('^[%w_:%-%.]+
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
function G.diagnostic(c,cfg,log)
  local s=G.snapshot(c,cfg)
  if s then log(string.format('LOCATION map=%s pawn=%s x=%.1f y=%.1f z=%.1f',s.map,s.actor,s.pos.x,s.pos.y,s.pos.z))
  else log('Controlled player / map unavailable') end
  for _,class in ipairs(cfg.diagnostic_classes or {}) do
    local list=safe(function() return FindAllOf(class) end) or {}
    log('CLASS '..class..' count='..#list)
    for i=1,math.min(#list,20) do
      local o=list[i]
      local n=safe(function() if valid(o) then return o:GetFullName() end end)
      if n then log(n) end
    end
  end
end
return G
) or #id>75 or id:lower()=='none' or id:lower()=='player0' then return nil end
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
function G.diagnostic(c,cfg,log)
  local s=G.snapshot(c,cfg)
  if s then log(string.format('LOCATION map=%s pawn=%s x=%.1f y=%.1f z=%.1f',s.map,s.actor,s.pos.x,s.pos.y,s.pos.z))
  else log('Controlled player / map unavailable') end
  for _,class in ipairs(cfg.diagnostic_classes or {}) do
    local list=safe(function() return FindAllOf(class) end) or {}
    log('CLASS '..class..' count='..#list)
    for i=1,math.min(#list,20) do
      local o=list[i]
      local n=safe(function() if valid(o) then return o:GetFullName() end end)
      if n then log(n) end
    end
  end
end
return G
