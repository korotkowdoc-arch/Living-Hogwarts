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
local strings,dialogues,quests={},{},{}
for _,q in ipairs(P.quests) do
  local loc={}
  for _,f in ipairs({'title','intro','objective','success','unavailable'}) do
    local id=q.id..'_'..f
    strings[id]=q[f]; loc[f]=id
    if f=='intro' or f=='success' or f=='unavailable' then
      dialogues[#dialogues+1]={name='MDD_'..id,key=id,subtitle=q[f],duration=math.max(3,math.min(14,#q[f]/25))}
    end
  end
  quests[#quests+1]={id=q.id,giver=q.giver,title_key=loc.title,objective_key=loc.objective,request_stat=q.id..'_request',result_stat=q.id..'_result',
    tasks={
      {step='greeting',type='On-Demand Greeting',speaker=q.giver,dialogue='MDD_'..loc.intro,wait=true},
      {step='request',type='Set Stat and Evaluate Stat',request_value=1,result_accepted=1,result_unavailable=2,result_in_progress=3},
      {step='work',type='Blueprint Evaluates Success',objective_key=loc.objective},
      {step='return',type='On-Demand Greeting',speaker=q.giver,dialogue='MDD_'..loc.success,wait=true}
    },unavailable_dialogue='MDD_'..loc.unavailable}
end
local function write(name,data)
  local f=assert(io.open(out..'/'..name,'wb')); assert(f:write(json(data),'\n')); assert(f:close())
end
write('quests.json',quests); write('localization-ru.json',strings); write('dialogue-assets.json',dialogues); write('runtime-bindings.json',{commands=commands,conditions=conditions})
print('Exported '..#quests..' quest sources and '..#dialogues..' dialogue asset definitions. Not a cooked mod.')
