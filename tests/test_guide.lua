package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local G=require('lh_guide'); local C=require('lh_core')
local s=C.new('ravenclaw'); local c=C.clock(1890,10,6,550); local id={name='Student',house='ravenclaw'}
local cfg={npc_labels={poppy='Поппи'}}
assert(C.apply(s,{id='walk',kind='social',activity='walk',npc='poppy',day=c.day,minute=c.minute}))
local pages=G.pages(s,c,id,cfg); assert(#pages>=5)
assert(pages[1].body:find('Student',1,true))
local seen=false
for _,p in ipairs(pages) do if p.body:find('Поппи',1,true) then seen=true end end
assert(seen)
local p,i=G.next(s,c,id,cfg,#pages); assert(i==1 and not p.body:find('Ctrl+F4',1,true))
cfg.developer_shortcuts=true
local debug_page,j=G.next(s,c,id,cfg,#pages); assert(j==1 and debug_page.body:find('Ctrl+F4',1,true))
print('PASS: native guide page model, relationships, school, cyclic navigation')
