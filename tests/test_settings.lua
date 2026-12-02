package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local S=require('lh_settings')
local base={notifications=true,observe_flight=true,school={min_minutes=10,zones={a=1}},food_station_types={[23]='large'}}
local cfg=S.merge(base,{notifications=false,school={zones={b=2}}},{food_station_types={}})
assert(not cfg.notifications and cfg.observe_flight and cfg.school.min_minutes==10)
assert(cfg.school.zones.b==2 and cfg.school.zones.a==nil and base.school.zones.a==1)
assert(next(cfg.food_station_types)==nil)
print('PASS: separate retained user settings and new defaults')
