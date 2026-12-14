package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local function obj(name,kind,t)
  t=t or {}; t.IsValid=function() return true end; t.GetFullName=function() return name end
  t.IsA=function(self,cls) return cls and cls.kind==kind end
  t.IsDead=function() return false end; t.InCombatMode=function() return false end
  t.K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end
  t.K2_GetActorRotation=function() return {Yaw=0} end
  return t
end
local world=' World.PersistentLevel.'
local rider=obj('Biped'..world..'Rider','player',{GetIsOnAMountOrInTransition=function() return true end})
local mount=obj('Creature'..world..'Mount','creature',{IsActivePlayerMount=function() return true end})
local pc=obj('Controller'..world..'PC','pc',{Pawn=mount,IsMoveInputIgnored=function() return false end})
local handler=obj('Handler'..world..'H','handler',{CreatureCharacter=mount,RiderCharacter=rider,RiderController=pc,CreatureMountType=3})
local component=obj('Component'..world..'C','component',{RiderCharacter=rider,OwnerCreatureCharacter=mount,GetMountHandler=function() return handler end,GetMovementState=function() return 1 end})
mount.GetMountComponent=function() return component end
local st=obj('state','state',{IsAsleep=function() return false end,IsDueling=function() return false end})
rider.GetCharacterStateInfo=function() return st end
local ui=obj('ui','ui',{IsAsyncScreenLoadInProgress=function() return false end})
local gs=obj('gs','gs',{IsGamePaused=function() return false end})
local classes={['/Script/Phoenix.Biped_Player']=obj('playerclass','cls',{kind='player'}),['/Script/Phoenix.FlyingBroom']=obj('broomclass','cls',{kind='broom'}),['/Script/Phoenix.Creature_Character']=obj('creatureclass','cls',{kind='creature'}),['/Script/Engine.Default__GameplayStatics']=gs}
function StaticFindObject(path) return classes[path] end
function FindFirstOf(name) if name=='UIManager' then return ui end end
function FindAllOf(name) if name=='CreatureMountHandler' then return {handler} end return {} end
package.preload.UEHelpers=function() return {GetPlayerController=function() return pc end} end
local G=require('lh_game')
local ctl=assert(G.controlled())
assert(ctl.player==rider and ctl.pawn==mount and ctl.mount.kind=='winged')
local snap=assert(G.snapshot({day=100,minute=480,stamp=144480},{}))
assert(snap.travel=='mount' and G.travel_snapshot(snap).mount_safe)
handler.RiderController=obj('other','pc')
assert(not G.controlled())
handler.RiderController=pc; pc.Pawn=rider
assert(G.controlled().pawn==mount)
component.GetMovementState=function() return 3 end
assert(G.controlled() and not G.travel_snapshot(G.snapshot({day=100,minute=480,stamp=144480},{})))
print('PASS: actual adapter against mocked controller, mount and rider identity; transition rejection')
