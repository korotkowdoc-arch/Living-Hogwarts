package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local S=require('lh_sleep')
local s=S.new()
local function view(i)
  local stamp=100*1440+1410+i*2
  return {actor='player',map='castle',key='bed',clock={stamp=stamp,day=math.floor(stamp/1440),minute=stamp%1440},wall=1800000000+i*2,own=true,asleep=true,combat=false}
end
assert(not S.sample(s,view(0)))
local result
for i=1,30 do local e=S.sample(s,view(i)); if e then result=e end end
assert(result and result.day==101 and result.amount==60)
assert(not S.sample(s,view(31)))
S.reset(s)
local function morning_view(i)
  local v=view(i); local stamp=101*1440+360+i*2
  v.clock={stamp=stamp,day=101,minute=stamp%1440}; return v
end
for i=0,30 do S.sample(s,morning_view(i)) end
local morning=morning_view(30)
local owned={actor='player',map='castle',key='bed',kind='bed'}
assert(not S.wake(s,morning,owned,false))
assert(not S.wake(s,morning,{actor='other',map='castle',key='bed',kind='bed'},true))
assert(S.wake(s,morning,owned,true))
assert(not S.wake(s,morning,owned,true))
S.reset(s)
S.sample(s,view(0)); assert(not S.sample(s,view(30)) and s.minutes==0)
local wrong=view(31); wrong.own=false
assert(not S.sample(s,wrong) and not s.previous)
print('PASS: continuous own-bed sleep, midnight, time jump, native wake ownership')
