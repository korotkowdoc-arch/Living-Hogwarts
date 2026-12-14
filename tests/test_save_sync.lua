package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local M=require('lh_save_sync')
-- use a pre-existing directory; unique files, no vanilla save access
local base=os.tmpname()
os.remove(base)
local root=base:match('^(.*)[/\\]')
if not root or not (root:match('^%a:[/\\]') or root:sub(1,1)=='/') then root=os.getenv('TEMP') or os.getenv('TMP') or '/tmp' end
local token=base:match('([^/\\]+)$'):gsub('[^%w]','')
local a=root..'/'..token..'a.sav'; local b=root..'/'..token..'b.sav'
local function write(p,data) local f=assert(io.open(p,'wb')); assert(f:write(data)); assert(f:close()) end
local slot=token..'a'; local slot2=token..'b'
write(a,'old'); write(b,'other')
local m=M.new({native_checkpoint_dir=root,native_save_files={{path=a,slot=slot},{path=b,slot=slot2}}})
assert(M.enabled(m))
assert(M.pre_save(m,'profile-one',1))
write(a,'new')
assert(M.post_save(m,2))
assert(M.begin_load(m,slot,0,3))
assert(not M.poll_load(m,4,true))
M.confirm_load(m); assert(not M.poll_load(m,4,true)); M.confirm_player(m)
assert(not M.poll_load(m,4,false))
local result=assert(M.poll_load(m,5,true)); assert(result.status=='matched' and result.profile=='profile-one')
assert(M.pre_save(m,'profile-two',6)); write(a,'later'); write(b,'changed')
assert(not M.post_save(m,7))
assert(M.begin_load(m,slot,0,8)); M.confirm_load(m); M.confirm_player(m)
assert(M.poll_load(m,9,true).status=='new')
write(a,'new'); assert(M.begin_load(m,slot,0,10)); M.confirm_load(m); M.confirm_player(m); write(a,'changed-again')
assert(M.poll_load(m,11,true).status=='changed')
assert(not M.begin_load(m,'unknown',0,12)); M.confirm_load(m); M.confirm_player(m); assert(M.poll_load(m,13,true).status=='unmapped')
-- A transient actor unload can keep history only when native load guards exist.
m.guard=true
local history={last=144480}; local who={name='Student',house='ravenclaw'}; local clock={stamp=144480}
assert(M.park(m,history,who,clock,20)); assert(M.resume(m,who,{stamp=144481},21)==history)
assert(M.park(m,history,who,clock,22)); assert(not M.resume(m,who,{stamp=144479},23))
assert(M.park(m,history,who,clock,24)); M.unknown_load(m,25); assert(not m.parked and not M.resume(m,who,clock,26))
M.confirm_load(m); M.confirm_player(m); assert(M.poll_load(m,27,true).status=='unmapped')
os.remove(a); os.remove(b)
-- remove the one test archive using the same bounded name calculation
local x,y=0,0; for i=1,3 do local n=('new'):byte(i); x=(x*131+n)%2147483647; y=(y*257+n)%2147483629 end
os.remove(root..'/'..slot..'-3-'..x..'-'..y..'.lhc')
print('PASS: native save exact bytes, load confirmation, ambiguous changes, old slot and source mutation')
