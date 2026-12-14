package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local A=require('lh_activities'); local C=require('lh_core'); local S=require('lh_store'); local M=require('lh_magic')
local function obj(t) t.IsValid=function() return true end; return t end
local G={is_player_id=function(v) return v=='Player0' end,item_id=function(v) if v and v~='None' then return v:lower() end end,text=function(v) return v end}
local ps=obj{GetPotionID=function() return 'Wiggenweld' end,GetUncollectedYield=function() return 3 end}
local site=obj{GetFullName=function() return 'site1' end,GetBrewingSiteState=function() return ps end}
local a=A.new()
A.potion_before(a,site,'NPC',G); assert(not A.potion_after(a,site,'Player0',true,1,G))
A.potion_before(a,site,'Player0',G); assert(not A.potion_after(a,site,'Player0',false,1,G))
A.potion_before(a,site,'Player0',G); local result=assert(A.potion_after(a,site,'Player0',true,1,G))
assert(result.amount==2 and result.reason=='wiggenweld')
assert(not A.potion_after(a,site,'Player0',true,1,G))
local ratio=1
local hs=obj{GetPlantID=function() return 'Dittany' end,GetGrowthProgressRatio=function() return ratio end,GetYield=function() return 5 end}
local plot=obj{GetFullName=function() return 'plot1' end,GetPlotState=function() return hs end}
A.herb_before(a,plot,'Player0',G); assert(not A.herb_after(a,plot,'Player0',G))
A.herb_before(a,plot,'Player0',G); ratio=0
local herb=assert(A.herb_after(a,plot,'Player0',G)); assert(herb.amount==1)
assert(not A.trade('vendor',1,0,G)); assert(A.trade('vendor',2,100,G).amount==100)
local clk=assert(C.clock(1890,10,6,550)); local s=S.new('hufflepuff')
assert(S.commit(s,M.assignment(clk,C.active(clk))))
assert(S.commit(s,A.event(result,clk,2)))
assert(S.commit(s,A.event({kind='craft',subject='potions',reason='edurus',amount=1},clk,3)))
assert(S.commit(s,assert(M.completion(s.state,clk,'potions'))))
assert(s.state.xp.potions==11 and s.state.points.hufflepuff==3)
assert(S.commit(s,A.event(A.trade('vendor',2,100,G),clk,5)))
assert(s.state.trade.vendor==100 and s.state.trade_count==1 and s.state.career.trade==2)
print('PASS: potion pre/post, player identity, failed collection, harvest state, sale proceeds, career and crafting assignments')
