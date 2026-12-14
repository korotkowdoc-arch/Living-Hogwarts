package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local T=require('lh_telemetry')
local t={seq=0,session='123-abc'}
local line=T.encode(t,{speed_cm=3500,boost_permille=500,boost=true,hover=false},1760000000)
assert(line=='LHFL1\t1760000000\t123-abc\t1\t1\t3500\t500\t1\t0\n')
assert(T.encode(t,nil,1760000000)=='LHFL1\t1760000000\t123-abc\t2\t0\t0\t0\t0\t0\n')
assert(T.encode(t,{speed_cm=10001,boost_permille=500,boost=true,hover=false},1760000000):match('\t0\t0\t0\t0\t0\n$'))
print('PASS: versioned flight telemetry, invalid frame neutralization')
