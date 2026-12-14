local R={}
local kinds={field_offer=true,field_cancel=true,meeting_plan=true,meeting_cancel=true,repair_offer=true,care_offer=true,contract_offer=true,project_offer=true,broom_course=true,broom_cancel=true}
local function id(v) return type(v)=='string' and #v<=64 and v:match('^[%w_]+$')~=nil end
local function owned(v) return id(v) and v:lower():match('^lh_')~=nil end
local function spec(v)
  return type(v)=='table' and v.authored==true and owned(v.mission) and id(v.step) and owned(v.request) and owned(v.result) and v.request:lower()~=v.result:lower() and kinds[v.kind]
end
function R.new() return {attempted={}} end
function R.reset(r) r.attempted={} end
local function valid_view(v,s)
  return v and v.active==true and v.step==s.step and v.complete==false and v.request==1 and v.result==0
end
function R.poll(r,entries,read,claim,execute,finish)
  local names,keys,usable={},{},{}
  for i,s in ipairs(entries or {}) do
    if i>48 then return nil end
    if spec(s) then
      local k=s.mission:lower()..':'..s.step:lower()
      local a,b=s.request:lower(),s.result:lower()
      names[a]=(names[a] or 0)+1; names[b]=(names[b] or 0)+1
      keys[k]=(keys[k] or 0)+1
      usable[#usable+1]={spec=s,key=k,a=a,b=b}
    end
  end
  local selected
  for _,e in ipairs(usable) do
    if keys[e.key]==1 and names[e.a]==1 and names[e.b]==1 and not r.attempted[e.key] then
      local v=read(e.spec)
      if valid_view(v,e.spec) then
        if selected then return nil,'ambiguous native requests' end
        selected=e
      end
    end
  end
  if not selected then return nil end
  local s=selected.spec
  r.attempted[selected.key]=true
  -- In-progress (3) is a persistent native claim. Never repeat an ambiguous dispatch.
  if claim(s)~=true then return 'claim_unconfirmed',s.mission end
  local ok,accepted=pcall(execute,s)
  if not ok then return 'dispatch_unconfirmed',s.mission end
  local result=accepted==true and 1 or 2
  if finish(s,result)~=true then return 'result_unconfirmed',s.mission end
  return result==1 and 'accepted' or 'unavailable',s.mission
end
return R
