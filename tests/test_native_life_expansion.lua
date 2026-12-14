package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local F=require('lh_field')
local Furniture=require('lh_furniture')
local A=require('lh_npc_activities')
local L=require('lh_lumos')
local flags={bed=false,library=true,study_action=221}
assert(Furniture.action(nil,flags,true).kind=='study')
assert(not Furniture.action(nil,flags,false))
assert(not Furniture.action({kind='meal',action=221},flags,true))
assert(Furniture.action({kind='study',action=221},flags,false).kind=='study')
assert(not Furniture.action({kind='study',action=0},flags,true))
local cfg={npc_leisure_windows={{720,840,'meal'},{900,1020,'study'},{1080,1320}},npc_auto_station_actions={meal=220,relax=146}}
assert(A.window({minute=730},cfg).activity=='meal')
assert(not A.window({minute=910},cfg))
assert(A.window({minute=1100},cfg).activity=='relax')
local l=L.new(); local lc={experimental_lumos_radius=true,lumos_manual_mode=true,developer_shortcuts=true}
assert(not L.enabled(l,lc)); assert(L.toggle(l)); assert(L.enabled(l,lc))
L.reset_mode(l); assert(not L.enabled(l,lc)); lc.developer_shortcuts=false; assert(L.enabled(l,lc))
local map='world'
local t={day=100,status='active',map=F.map_id(map),target='anchor',activity='solo',started='start'}
local target={id='anchor',map=map,available=true,pos={x=12000,y=0,z=0}}
local function v(i,x,mode)
  return {clock={day=100,minute=480+i,stamp=144480+i},wall=1000+i*2,map=map,actor='student',travel=mode,onfoot=mode=='foot',combat=false,asleep=false,air_safe=true,flight={actor='broom',force_landing=false},pos={x=x,y=0,z=0}}
end
local f=F.new()
local h=v(0,0,'broom'); h.yaw=0
assert(F.hint(t,h,target):find('120 м',1,true))
assert(F.hint(t,h,target):find('прямо',1,true))
assert(not F.hint(t,h,{id='other',map=map,available=true,pos=target.pos}))
for i=0,9 do assert(not F.sample(f,t,v(i,math.min(12000,i*1500),'broom'),target,true,true),'airborne arrival must not complete') end
assert(not F.sample(f,t,v(10,12000,'foot'),target,true,true))
local e
for i=11,13 do e=F.sample(f,t,v(i,12000,'foot'),target,true,true) end
assert(e and e.kind=='field_done' and e.amount>=120)
F.reset(f); t.activity='companion'; t.npc='poppy'
for i=0,9 do assert(not F.sample(f,t,v(i,math.min(12000,i*1500),'broom'),target,true,true)) end
assert(f.metres==0)
F.reset(f); t.activity='solo'; t.npc=nil
F.sample(f,t,v(0,0,'broom'),target,true,true)
F.sample(f,t,v(1,12000,'broom'),target,true,true)
assert(f.metres==0,'jump beyond speed guard')
print('PASS: native station selection, configured student windows, Lumos mode, broom expedition and landing guard')
