package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local notes, logs={},{}; local minute=550; local loaded=true; local task; local keys={}
local function obj(t) t.IsValid=function() return true end; return t end
local q=obj{GetCalendarYear=function() return 1890 end,GetMonthOfTheYear=function() return 10 end,GetDayOfTheMonth=function() return 6 end,GetMinuteOfTheDay=function() return minute end}
local hud=obj{HUDWidgetRef=obj{TextNotificationPanel=obj{AddNotification=function(self,msg) notes[#notes+1]=msg end}}}
function FindFirstOf(name) if not loaded then return nil end; return ({Scheduler=q,Biped_Player=obj{},PhoenixHUD=hud})[name] end
function ExecuteInGameThread(fn) fn() end
function LoopAsync(ms,fn) assert(ms>=1000); task=fn end
Key={F10=121}; function RegisterKeyBind(k,fn) keys[k]=fn end
function StaticFindObject(path) if path=='/Script/Engine.PlayerController:ClientRestart' then return obj{} end; error('disabled probes must not run') end
local restart
function RegisterHook(path,fn) assert(path=='/Script/Engine.PlayerController:ClientRestart'); restart=fn end
local oldprint=print; print=function(s) logs[#logs+1]=s end
dofile('LivingHogwarts/Scripts/main.lua')
assert(task and keys[121]); assert(task()==false); assert(#notes==1); task(); assert(#notes==1)
minute=665; task(); assert(#notes==2); keys[121](); assert(#notes==3)
loaded=false; task(); keys[121](); assert(#notes==3)
print=oldprint; print('PASS: mocked UE4SS adapter, clock, notification deduplication, F10, absent player, disabled probes')
