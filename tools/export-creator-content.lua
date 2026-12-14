-- Run from repository root with Lua 5.3+. Produces authoring source, not cooked uassets.
package.path='LivingHogwarts/Scripts/?.lua;'..package.path
local P=require('lh_content')
local out=assert(arg[1],'provide an existing output directory')
local function json(v)
  local t=type(v)
  if t=='string' then return '"'..v:gsub('[%z\1-\31\\"]',function(c)
    local map={['\n']='\\n',['\r']='\\r',['\t']='\\t',['\\']='\\\\',['"']='\\"'}
    return map[c] or string.format('\\u%04x',c:byte())
  end)..'"'
  elseif t=='number' or t=='boolean' then return tostring(v)
  elseif t=='table' then
    local keys={}; local n=0; local array=true
    for k in pairs(v) do n=n+1; if type(k)~='number' or k<1 or k~=math.floor(k) then array=false end; keys[#keys+1]=k end
    if array and n==#v then local a={}; for _,x in ipairs(v) do a[#a+1]=json(x) end; return '['..table.concat(a,',')..']' end
    table.sort(keys); local a={}; for _,k in ipairs(keys) do a[#a+1]=json(k)..':'..json(v[k]) end; return '{'..table.concat(a,',')..'}'
  end
  error('unsupported JSON value')
end
local commands,conditions=P.bindings()
local strings,dialogues,quests,stats={},{},{},{}
for _,q in ipairs(P.quests) do
  local loc={}
  for _,f in ipairs({'title','intro','objective','success','unavailable'}) do
    local id=q.id..'_'..f
    strings[id]=q[f]; loc[f]=id
    if f=='intro' or f=='success' or f=='unavailable' then
      dialogues[#dialogues+1]={name='MDD_'..id,key=id,subtitle=q[f],duration=math.max(3,math.min(14,#q[f]/25))}
    end
  end
  stats[#stats+1]=q.id..'_request'; stats[#stats+1]=q.id..'_result'
  quests[#quests+1]={id=q.id,giver=q.giver,title_key=loc.title,objective_key=loc.objective,request_stat=q.id..'_request',result_stat=q.id..'_result',
    tasks={
      {step='greeting',type='On-Demand Greeting',speaker=q.giver,dialogue='MDD_'..loc.intro,wait=true},
      {step='request',tasks={{type='Set Stat',stat=q.id..'_request',value=1},{type='Check Stat',stat=q.id..'_result',comparison='equal',value=1}},branch_result={unavailable=2,interrupted=3},note='Result 3 is a claimed request, not completion; on reload use an authored refusal/exit branch, never reissue silently.'},
      {step='work',type='Blueprint Evaluates Success',objective_key=loc.objective},
      {step='return',type='On-Demand Greeting',speaker=q.giver,dialogue='MDD_'..loc.success,wait=true}
    },unavailable_dialogue='MDD_'..loc.unavailable,completion_task='Complete Quest, Player-facing',one_shot=true}
end
local function write_text(name,data)
  local path=out..'/'..name
  local f=io.open(path,'rb')
  if f then local existing=f:read('*a'); f:close(); assert(existing==data,'refusing to overwrite different file: '..path); return end
  f=assert(io.open(path,'wb')); assert(f:write(data)); assert(f:close())
end
local function write(name,data) write_text(name,json(data)..'\n') end
write('quests.json',quests); write('localization-ru.json',strings); write('dialogue-assets.json',dialogues); write('runtime-bindings.json',{commands=commands,conditions=conditions})
local sql={'-- Living Hogwarts: authored StatsDynamic additions only. Merge into your mod, never the base game.'}
for _,id in ipairs(stats) do
  assert(id:match('^lh_[%w_]+$'))
  sql[#sql+1]="INSERT INTO StatsDynamic (StatID, Value) SELECT '"..id.."', 0 WHERE NOT EXISTS (SELECT 1 FROM StatsDynamic WHERE lower(StatID)='"..id.."');"
end
write_text('ModEdits.sql',table.concat(sql,'\n')..'\n')
print('Exported '..#quests..' quest sources, '..#dialogues..' dialogue definitions and '..#stats..' stat rows. Not a cooked mod.')
