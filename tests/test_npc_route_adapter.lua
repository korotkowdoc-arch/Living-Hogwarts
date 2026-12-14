package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local G=require('lh_game')
local function obj(t) t.IsValid=function() return true end; return t end
local function actor(name,x)
  local p=obj{CharacterMovement={MovementMode=1},ConversationComponent=obj{GetCurrentConversation=function() return nil end}}
  p.GetFullName=function() return 'Biped_Character Castle.PersistentLevel.'..name end
  p.K2_GetActorLocation=function() return {X=x,Y=0,Z=0} end
  p.IsDead=function() return false end; p.InCombatMode=function() return false end
  p.GetIsOnAMountOrInTransition=function() return false end
  p.GetCharacterStateInfo=function() return obj{IsAsleep=function() return false end} end
  return p
end
local player,npc=actor('Player',0),actor('Poppy',1500)
local nav=obj{PathTargetType=0}
local writes=0
nav.SetStaticPathTarget=function(self,p) assert(p.X==1500); writes=writes+1; self.PathTargetType=1 end
local busy=false
local se=obj{IsEnabled=function() return true end,CurrentlyInFlesh=function() return true end,GetFlesh=function() return npc end,
  IsInPlayerInteraction=function() return busy end,IsInTransit=function() return false end,IsWaitingForStation=function() return false end}
local pm=obj{GetScheduledEntityFromActor=function(self,target) assert(target==npc); return se end}
local rows={npc}
local ui=obj{IsAsyncScreenLoadInProgress=function() return false end}
function FindFirstOf(name) if name=='UIManager' then return ui end end
function FindAllOf(name) return ({PathNavigationManager={nav},Biped_Character=rows,PopulationManager={pm}})[name] or {} end
G.controlled=function() return {travel='foot',player=player,controller={IsMoveInputIgnored=function() return false end}} end
G.npc_id=function(o) return o==npc and 'poppy' or nil end
assert(G.npc_route('Castle','poppy') and writes==1)
assert(not G.npc_route('Castle','poppy') and writes==1,'existing route must survive')
nav.PathTargetType=0
busy=true; assert(not G.npc_route('Castle','poppy') and writes==1)
busy=false; rows={npc,npc}; assert(not G.npc_route('Castle','poppy') and writes==1)
rows={npc}; assert(not G.npc_route('Other','poppy') and writes==1)
se.GetFlesh=function() return player end
assert(not G.npc_route('Castle','poppy') and writes==1,'scheduled entity must match actor')
se.GetFlesh=function() return npc end
assert(G.npc_route('Castle','poppy') and writes==2)
print('PASS: native social waypoint dispatch, ownership, active route and actor guards (mocked)')
