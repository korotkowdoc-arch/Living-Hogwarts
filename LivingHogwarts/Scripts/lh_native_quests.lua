-- Bridge real committed outcomes into explicitly authored native quest conditions.
-- Does not create missions, modify vanilla IDs, or force quest tracking.
local Q={}
local allowed={field_done=true,broom_race=true,broom_course=true,care_job_done=true,repair_job_done=true,repair_route_done=true,repair_recovered=true,contract_done=true,project_done=true,meet_done=true,class_grade=true,assignment_done_v2=true,academy_term=true}
local function text(v) return type(v)=='string' and #v>0 and #v<=100 end
function Q.new() return {active={},pending={},attempted={}} end
function Q.reset(q) q.active={}; q.pending={}; q.attempted={}; q.next_scan=nil end
local function spec(v)
  return type(v)=='table' and text(v.mission) and v.mission:lower():match('^lh_[%w_]+$') and text(v.step) and allowed[v.kind] and v.authored==true
end
local function key(v) return v.mission:lower()..':'..v.step end
local function match(v,e)
  if e.kind~=v.kind then return false end
  for _,f in ipairs({'npc','subject','reason','activity','spell','amount'}) do if v[f]~=nil and e[f]~=v[f] then return false end end
  return true
end
function Q.observe(q,entries,c,wall,read)
  if q.next_scan and wall<q.next_scan then return end
  q.next_scan=wall+3
  local found={}
  for i,v in ipairs(entries or {}) do
    if i>32 then break end
    if spec(v) then
      local k=key(v)
      if not found[k] then
        found[k]=true
        -- Linked content is queried only after an exact accepted activity has proof.
        if v.linked~=true then
          local view=read(v)
          if view and view.active==true and view.step==v.step and view.complete==false then q.active[k]={spec=v,day=c.day,minute=c.minute}
          else q.active[k]=nil; q.pending[k]=nil end
        else q.active[k]=nil end
      else q.active[k]=nil; q.pending[k]=nil; q.attempted[k]=true end
    end
  end
  for k in pairs(q.active) do if not found[k] then q.active[k]=nil; q.pending[k]=nil end end
end
function Q.prove(q,e)
  for k,v in pairs(q.active) do
    if not q.attempted[k] and not q.pending[k] and (e.day>v.day or e.day==v.day and e.minute>=v.minute) and match(v.spec,e) then q.pending[k]={spec=v.spec,id=e.id} end
  end
end
function Q.prove_live(q,entries,e,read)
  local found={}
  for i,v in ipairs(entries or {}) do
    if i>48 then return end
    if spec(v) then local k=key(v); found[k]=(found[k] or 0)+1 end
  end
  for _,v in ipairs(entries or {}) do
    if spec(v) and v.linked~=true and found[key(v)]==1 and match(v,e) then
      local k=key(v)
      if not q.attempted[k] and not q.pending[k] then
        local view=read(v)
        if view and view.active==true and view.step==v.step and view.complete==false then
          q.active[k]={spec=v,day=e.day,minute=e.minute}
          q.pending[k]={spec=v,id=e.id}
        end
      end
    end
  end
end
function Q.queue_links(q,entries,state,read)
  local count={}
  for _,v in ipairs(entries or {}) do if spec(v) then local k=key(v); count[k]=(count[k] or 0)+1 end end
  for _,v in ipairs(entries or {}) do
    if spec(v) and v.linked==true and count[key(v)]==1 then
      local k=key(v); local l=state.quest_links[v.mission:lower()]
      if l and (not v.link_kind or l.kind==v.link_kind) and l.proof and not l.attempted and not q.attempted[k] and not q.pending[k] then
        local view=read(v)
        if view and view.active==true and view.step==v.step and view.complete==false then q.pending[k]={spec=v,id=l.proof} end
      end
    end
  end
end
function Q.dispatch(q,read,complete,before)
  local keys={}; for k in pairs(q.pending) do keys[#keys+1]=k end; table.sort(keys)
  local k=keys[1]; if not k then return nil end
  local p=q.pending[k]; q.pending[k]=nil
  local v=read(p.spec)
  if not v or v.active~=true or v.complete~=false or v.step~=p.spec.step then return nil end
  q.attempted[k]=true -- at most one native attempt, even if readback is ambiguous
  if p.spec.linked==true and (not before or before(p.spec)~=true) then return 'receipt_unconfirmed',p.spec.mission end
  if complete(p.spec)==true then return 'confirmed',p.spec.mission end
  return 'unconfirmed',p.spec.mission
end
return Q
