-- Living Hogwarts 0.3.0: school, life, economy, travel and isolated profile runtime.
-- UE4SS resolves modules in the mod's Scripts directory.
local Core=require('lh_core')
local C=require('lh_settings').load()
local Store=require('lh_store')
local SaveSync=require('lh_save_sync')
local saves=SaveSync.new(C)
local Observe=require('lh_observe')
local Game=require('lh_game')
local Magic=require('lh_magic')
local Activities=require('lh_activities')
local Life=require('lh_life')
local life=Life.new()
local Companion=require('lh_companion')
local companion=Companion.new()
local MeetingCompanion=require('lh_meeting_companion')
local meeting_companion=MeetingCompanion.new()
local Beasts=require('lh_beasts')
local School=require('lh_school')
local beasts=Beasts.new()
local Meals=require('lh_meals')
local Shared=require('lh_shared')
local meals=Meals.new()
local shared=Shared.new()
local Flight=require('lh_flight')
local Telemetry=require('lh_telemetry')
local telemetry=C.dual_sense_telemetry and Telemetry.new(C.flight_telemetry_path) or nil
local flight=Flight.new()
local Travel=require('lh_travel')
local journey=Travel.new()
local Field=require('lh_field')
local field=Field.new()
local Guide=require('lh_guide')
local Economy=require('lh_economy')
local Contracts=require('lh_contracts')
local economy=Economy.new()
local NPC=require('lh_npc')
local NPCActivities=require('lh_npc_activities')
local npc_activities=NPCActivities.new()
local Astronomy=require('lh_astronomy')
local people=NPC.new()
local astronomy=Astronomy.new()
local Home=require('lh_home')
local World=require('lh_world')
local EventRoutes=require('lh_event_routes')
local event_routes=EventRoutes.new()
local Dialogue=require('lh_dialogue')
local NativeFlow=require('lh_native_flow')
local NativeQuests=require('lh_native_quests')
local QuestRequests=require('lh_quest_requests')
local QuestLinks=require('lh_quest_links')
local content=require('lh_content')
local native_quests=NativeQuests.new()
local quest_requests=QuestRequests.new()
local quest_commands,quest_conditions={},{}
if C.native_creator_content then quest_commands,quest_conditions=content.bindings() end
for _,v in ipairs(C.native_quest_requests or {}) do quest_commands[#quest_commands+1]=v end
if C.experimental_native_quest_conditions then for _,v in ipairs(C.native_quest_conditions or {}) do quest_conditions[#quest_conditions+1]=v end end
local home=Home.new()
local world=World.new()
local dialogue=Dialogue.new()
local native_flow=NativeFlow.new()
local Bonds=require('lh_bonds')
local Repair=require('lh_repair')
local RepairJobs=require('lh_repair_jobs')
local CareJobs=require('lh_care_jobs')
local Lumos=require('lh_lumos')
local lumos=Lumos.new()
local Utility=require('lh_utility')
local utility=Utility.new()
local repair=Repair.new()
local meeting_activity='any'
local StationLife=require('lh_station_life')
local Furniture=require('lh_furniture')
local StationPrompt=require('lh_station_prompt')
local Greetings=require('lh_greetings')
local greetings=Greetings.new()
local furniture=Furniture.new()
local station_prompt=StationPrompt.new()
local Terms=require('lh_terms')
local Input=require('lh_input')
local Zones=require('lh_zones')
local Classwork=require('lh_classwork')
local Teacher=require('lh_teacher')
local teacher=Teacher.new()
local Projects=require('lh_projects')
local Mastery=require('lh_mastery')
local Wages=require('lh_wages')
local Sleep=require('lh_sleep')
local sleep=Sleep.new()
local BroomCourse=require('lh_broom_course')
local course=BroomCourse.new()
local Routines=require('lh_routines')
local SpellCooldown=require('lh_spell_cooldown')
local spell_cooldown=SpellCooldown.new()
local mastery=Mastery.new()
local guide_input=Input.new()
local station_life=StationLife.new()
local guide_index=0
local field_cache={map=nil,id=nil,target=nil,wall=0}
local last_snapshot=nil
local restart_pending=false
local work=Activities.new()
local identity=nil
local cast_debounce={}
local store=Store.new(C.house)
local observer=Observe.new()
local s=store.state
local last_clock=nil
local actor=nil
local suspended=false
local function log(m) print('[LivingHogwarts] '..tostring(m)..'\n') end
local function valid(o) return o~=nil and o:IsValid() end
local function safe(label,fn)
  local ok,v=pcall(fn); if not ok then log(label..': '..tostring(v)); return nil end; return v
end
local function clock() return Game.clock() end
local function notify(msg)
  log(msg)
  if not C.notifications then return end
  safe('HUD',function()
    local hud=FindFirstOf('PhoenixHUD')
    if valid(hud) and valid(hud.HUDWidgetRef) and valid(hud.HUDWidgetRef.TextNotificationPanel) then
      hud.HUDWidgetRef.TextNotificationPanel:AddNotification(msg)
    end
  end)
end
local function release_mastery()
  if mastery.owned then
    local restored=Mastery.release(mastery,Game.cooldown_view(),Game.cooldown_write)
    if not restored then log('Native cooldown lease could not be restored; no blind overwrite') end
  end
  Mastery.reset(mastery)
end
local function reset_session(reason,streaming)
  if streaming and not suspended then SaveSync.park(saves,store,identity,last_clock,os.time())
  elseif not streaming then SaveSync.drop_park(saves) end
  SaveSync.cancel_save(saves)
  if utility.owned then Utility.release(utility,Game.revelio_view(nil,clock()),Game.revelio_scale) end
  Utility.reset(utility)
  if StationPrompt.release(station_prompt,Game.station_prompt_read,Game.station_prompt_write) then StationPrompt.reset(station_prompt)
  elseif station_prompt.owned then station_prompt.retiring=true
  else log('Native station permission no longer matches; no blind overwrite') end
  release_mastery()
  if lumos.owned then Lumos.release(lumos,Game.lumos_view(clock(),true),Game.lumos_radius) end; Lumos.reset(lumos); Lumos.reset_mode(lumos)
  if store.path then suspended=true end
  store=Store.new(C.house); s=store.state
  guide_index=0; meeting_activity='any'; Game.reset_guide()
  if telemetry then Telemetry.write(telemetry,nil) end
  identity=nil; cast_debounce={}; SpellCooldown.reset(spell_cooldown); Activities.reset(work); Life.reset(life); Companion.reset(companion); MeetingCompanion.reset(meeting_companion); Sleep.reset(sleep); BroomCourse.reset(course); Teacher.reset(teacher); Beasts.reset(beasts); Meals.reset(meals); Shared.reset(shared); Economy.reset(economy); NPC.reset(people); NPCActivities.reset(npc_activities); Astronomy.reset(astronomy); Home.reset(home); World.reset(world); EventRoutes.reset(event_routes); Dialogue.reset(dialogue); NativeFlow.reset(native_flow); NativeQuests.reset(native_quests); QuestRequests.reset(quest_requests); Repair.reset(repair); StationLife.reset(station_life); Furniture.reset(furniture); Greetings.reset(greetings); Input.reset(guide_input)
  Observe.reset(observer); Flight.reset(flight); Travel.reset(journey); Field.reset(field); field_cache={map=nil,id=nil,target=nil,wall=0}; last_clock=nil; actor=nil; last_snapshot=nil; restart_pending=false
  log('Session reset: '..reason..(suspended and '; profile detached; safe reattachment required' or ''))
end
local function commit(e)
  if suspended or not identity or restart_pending or saves.load then return false end
  if C.natural_progress and e and not s.seen[e.id] then
    local c={day=e.day,minute=e.minute}
    if C.academic_programme and not s.academy.start and e.kind=='presence' then local start=Terms.start(s,c); if start then commit(start) end end
    if C.practical_assignments and s.academy.completed and (e.kind=='spell' or e.kind=='craft' or e.kind=='beast_care') and e.subject then
      for _,offer in ipairs(Magic.advanced(s,c,C)) do if offer.subject==e.subject then commit(offer); break end end
    end
    local job=Contracts.source(e)
    if C.daily_contracts and job then
      for _,offer in ipairs(Contracts.offers(s,c,C)) do if offer.subject==job then commit(offer); break end end
    end
    local project=Projects.source(e)
    if C.weekly_projects and project then
      for _,offer in ipairs(Projects.offers(s,c,C)) do if offer.subject==project then commit(offer); break end end
    end
    if C.care_jobs and e.kind=='beast_care' and (e.reason=='feed' or e.reason=='brush') and not s.care_jobs[e.day] then
      local offer=CareJobs.from_effect(s,e)
      if offer then commit(offer) end
    end
    if C.repair_jobs and e.kind=='repair' and type(e.activity)=='string' and e.activity:match('^map%d+$') and not RepairJobs.current(s,c) then
      local offer=RepairJobs.from_effect(s,e)
      if offer then commit(offer) end
    end
    if suspended then return false end
  end
  local ok,err=Store.commit(store,e); s=store.state
  if not ok then
    if store.locked then suspended=true; log('Progress suspended: '..tostring(err)) end
    return false
  end
  if #quest_conditions>0 then NativeQuests.prove_live(native_quests,quest_conditions,e,Game.native_quest_view) end
  if e.kind=='presence' then notify('Посещение занятия зачтено: +2 балла факультету')
  elseif e.kind=='classwork' then log('Verified classroom result: '..e.subject..' '..e.spell)
  elseif e.kind=='class_grade' then notify('Зачёт Living Hogwarts: '..e.score..'/100 | +2 балла факультету')
  elseif e.kind=='practice' then log('Verified player spell attempt: '..e.spell)
  elseif e.kind=='encounter' then log('Observed encounter: '..e.npc)
  elseif e.kind=='interaction' then log('NPC interaction: '..e.npc)
  elseif e.kind=='spell' then log('Verified target effect: '..e.spell)
  elseif e.kind=='assignment' or e.kind=='assignment_v2' or e.kind=='assignment_advanced' then
    if e.reason=='care' then notify('Практикум: позаботься о двух разных существах в виварии до полуночи')
    elseif e.reason=='craft' then notify('Практическое задание: получить два разных результата по предмету до полуночи')
    else notify('Практическое задание: успешно воздействовать двумя разными чарами этой дисциплины до полуночи') end
  elseif e.kind=='assignment_done' or e.kind=='assignment_done_v2' then notify(s.assignment_advanced[e.day..':'..e.subject..':'..e.reason] and 'Свободный практикум выполнен: +5 XP' or 'Практическое задание выполнено: +3 балла факультету')
  elseif e.kind=='craft' then log('Verified craft: '..e.subject..' '..e.reason..' x'..e.amount)
  elseif e.kind=='trade' then log('Verified vendor proceeds: '..e.reason..' +'..e.amount..' knuts')
  elseif e.kind=='expense' then log('Verified purchase debit: '..e.reason..' -'..e.amount)
  elseif e.kind=='purchase' or e.kind=='forage' then log('Verified '..e.kind..': '..e.reason..' x'..e.amount)
  elseif e.kind=='contract_done' then notify('Рабочее задание выполнено: '..Contracts.specs[e.subject].label)
  elseif e.kind=='project_done' then notify('Проект завершён: '..Projects.specs[e.subject].name..' | репутация Living Hogwarts +5')
  elseif e.kind=='beast_care' then log('Verified creature care: '..e.npc..' '..e.reason)
  elseif e.kind=='qualification' then notify('Получена квалификация Living Hogwarts: '..e.subject..' '..e.amount..'/3')
  elseif e.kind=='routine' then log('Observed rest interval')
  elseif e.kind=='dialogue' then log('Observed NPC choice: '..e.npc..' '..e.reason..' '..e.score)
  elseif e.kind=='academy_start' then notify('Начата учебная программа Living Hogwarts')
  elseif e.kind=='academy_term' then notify(e.amount==3 and 'Авторская учебная программа завершена!' or ('Учебный этап зачтён: '..e.amount..'/3'))
  elseif e.kind=='station_life' then log('Verified native station activity: '..e.reason)
  elseif e.kind=='social' and e.activity=='relax' then notify('Совместный отдых: '..e.npc..' | доверие +2')
  elseif e.kind=='social' and e.activity=='meal' then notify('Совместное время за столом: '..e.npc..' | доверие +1')
  elseif e.kind=='bed_sleep' then notify('Подтверждён непрерывный сон в своей кровати')
  elseif e.kind=='broom_course' or e.kind=='broom_race' then
    local record=e.kind=='broom_race' and s.broom_records[BroomCourse.key(e.reason,e.activity,e.subject,e.spell,e.npc)]
    notify('Полёт завершён: '..e.score..' сек. | '..e.amount..' м'..(record and (' | рекорд маршрута '..record.best..' сек.') or '')..' | опыт лётчика +3')
  elseif e.kind=='home_wait' then notify('Ожидание до утра завершено')
  elseif e.kind=='world_seen' then log('Witnessed native event completion: '..e.reason)
  elseif e.kind=='meet_plan' or e.kind=='meet_plan_routine' or e.kind=='meet_plan_window' then notify('Личный план встречи: '..e.npc..' | '..NPC.activity_labels[e.activity or 'any']..(e.kind=='meet_plan_routine' and ' | время по наблюдениям' or e.kind=='meet_plan_window' and ' | свободное окно календаря' or '')..(C.developer_shortcuts and ' | дневник Ctrl+F4' or ''))
  elseif e.kind=='meet_cancel' then notify('Личный план отменён: '..e.npc)
  elseif e.kind=='meet_done' then
    local meeting=s.meetings[e.day..':'..e.npc]
    notify((meeting and meeting.activity=='outing' and 'Совместная прогулка и занятие завершены: ' or 'Встреча состоялась: ')..e.npc)
  elseif e.kind=='astronomy' then notify('Созвездие изучено: '..e.reason..' | +2 балла')
  elseif e.kind=='field_offer' or e.kind=='field_offer_chain' then notify((e.kind=='field_offer_chain' and 'Экспедиция: участок '..s.field_trip.ordinal..'/3 | ' or 'Полевое поручение: ')..e.reason..' | '..e.amount..' м'..(e.npc and ' | '..e.npc or ''))
  elseif e.kind=='field_cancel' then notify('Полевое поручение отменено')
  elseif e.kind=='field_done' then notify('Полевое поручение выполнено'..((s.field_counts[e.day] or 0)==1 and ': +2 балла' or ': опыт исследователя')..(e.npc and ' | совместное приключение' or ''))
  elseif e.kind=='flight' then log('Verified broom flight: '..e.amount..' m')
  elseif e.kind=='food_used' then notify('Подтверждён расход еды: '..e.reason..' x'..e.amount)
  elseif e.kind=='meal_observed' then log('Completed player food animation: '..e.activity)
  elseif e.kind=='social' and e.activity=='study' then notify('Практика в компании: '..e.npc..' | доверие +2 (Living Hogwarts)')
  elseif e.kind=='social' and e.activity=='walk' then notify('Совместная прогулка: '..e.npc..' | доверие +2 (Living Hogwarts)') end
  if C.observe_teachers and e.kind=='classwork' and not s.academy.completed then
    local proof=safe('supervised practice',function()
      local c=clock(); if not c then return nil end
      local v=Game.teacher_view(Game.snapshot(c,C),Core.active(c,s),C)
      return Teacher.evidence(teacher,s,e,v)
    end)
    if proof and commit(proof) then notify('Практический результат в присутствии преподавателя') end
  end
  if C.repair_jobs and e.kind=='repair' then
    local result=RepairJobs.complete(s,e)
    if result and commit(result) then notify('Поручение по восстановлению выполнено | опыт мастера +3 | заработано 25 монет'..(C.developer_shortcuts and '. F12 — следующий предмет' or '')) end
  end
  if C.care_jobs and e.kind=='beast_care' then
    local done=CareJobs.done(s,{day=e.day,minute=e.minute})
    if done and commit(done) then notify('Уход за существом завершён | опыт смотрителя +3 | заработано 30 монет') end
  end
  -- Classroom evidence is sampled synchronously after a verified source event.
  -- No cached position or source from another character is accepted.
  if C.school_assessments then
    local sub=Classwork.source(e)
    if sub and not s.academy.completed then
      local proof=safe('classroom evidence',function()
        local c=clock(); local current=Game.identity()
        if not c or not current or current.name~=identity.name or current.house~=identity.house then return nil end
        local lesson=Core.active(c,s)
        if not lesson or lesson[3]~=sub then return nil end
        return Classwork.evidence(s,e,c,Game.snapshot(c,C),lesson,C.school)
      end)
      if proof then commit(proof) end
    elseif e.kind=='classwork' or e.kind=='presence' then
      local grade=Classwork.grade(s,{day=e.day,minute=e.minute},e.subject)
      if grade then commit(grade) end
    end
  end
  if C.weekly_projects and Projects.source(e) then
    for _,done in ipairs(Projects.completions(s,{day=e.day,minute=e.minute})) do commit(done) end
  end
  -- Report verified outing progress only after its journal event commits.
  local meeting=e.npc and s.meetings[e.day..':'..e.npc]
  if meeting and meeting.activity=='outing' and meeting.status=='planned' and meeting.stages and not meeting.evidence then
    if meeting.stages.travel==e.id then notify('Совместная встреча: прогулка зачтена, осталось совместное занятие')
    elseif meeting.stages.activity==e.id then notify('Совместная встреча: занятие зачтено, осталась прогулка или путешествие') end
  end
  return true
end
local errors=0
local pending=false
-- Used by BOTH native conversation choices and Creator Kit quest requests.
-- Returns true only for a committed acceptance or an actually armed local activity.
local function execute_native_request(req,c,snap)
  if not req or not identity or suspended or restart_pending or saves.load or store.locked then return false end
  local function accept(e)
    if e and commit(e) then return true,e end
    return false
  end
  if req.kind=='meeting_plan' and C.npc_life then
    local e=NPC.plan(s,c,req.npc,req.activity,C.persistent_npc_routines)
    return accept(e)
  elseif req.kind=='meeting_cancel' and C.npc_life then
    local e=NPC.cancel(s,c,req.npc); return accept(e)
  elseif req.kind=='field_offer' and C.field_trips and snap then
    local e=Field.offer(s,c,snap,Game.landmarks(snap.map),store.count+1,not req.linked and C.school_expeditions,C.broom_field_trips,C.mount_field_trips)
    if e and commit(e) then
      Field.reset(field); field_cache={map=nil,id=nil,target=nil,wall=0}
      if C.experimental_field_navigation then Game.field_route(snap.map,e.reason) end
      return true,e
    end
  elseif req.kind=='field_cancel' and C.field_trips then
    local e=Field.cancel(Field.active(s,c),c,store.count+1)
    if e and commit(e) then Field.reset(field); return true,e end
  elseif req.kind=='repair_offer' and C.repair_jobs then
    -- First restoration only for this one-shot authored quest; a different
    -- already accepted job must not be mistaken for this quest's acceptance.
    local e=RepairJobs.choose(s,c,Game.repair_job_targets(c))
    return accept(e)
  elseif req.kind=='care_offer' and C.care_jobs then
    local e=CareJobs.choose(s,c,Game.care_job_targets())
    return accept(e)
  elseif req.kind=='contract_offer' and C.daily_contracts then
    for _,e in ipairs(Contracts.offers(s,c,C)) do if e.subject==req.subject then return accept(e) end end
  elseif req.kind=='project_offer' and C.weekly_projects then
    for _,e in ipairs(Projects.offers(s,c,C)) do if e.subject==req.subject then return accept(e) end end
  elseif req.kind=='broom_course' and C.broom_courses and snap then
    local entry=(C.native_broom_courses or {})[req.course]
    if BroomCourse.arm(course,snap,entry,Game.landmarks(snap.map)) then return true end
  elseif req.kind=='broom_cancel' then
    if course.run or course.ticket then BroomCourse.reset(course); return true end
  elseif req.kind=='wage_claim' and C.experimental_native_wages and store.path and not store.locked then
    local ok,msg=Wages.claim(s,c,Game.wage_view(C),commit,function(view,amount) return Game.wage_credit(C,view,amount) end,clock,function(view,amount) return Game.wage_preflight(C,view,amount) end)
    if msg then notify(msg) end
    return ok==true
  end
  return false
end
local function tick()
  local ok,err=pcall(function()
    local c=clock()
    if not c then
      if last_clock or restart_pending then reset_session('player unavailable',true) end
      return
    end
    if last_clock and c.stamp<last_clock.stamp then reset_session('clock rewind') end
    local snap=Game.snapshot(c,C)
    local current=snap and Game.identity()
    SaveSync.expire(saves,os.time())
    if saves.load then
      local view=current and Game.current_dialogue()
      local loaded=SaveSync.poll_load(saves,os.time(),view and view.active==false and view.ready==true)
      if not loaded then return end
      reset_session('native load checkpoint')
      if not current then return end
      identity=current; store=Store.new(current.house); s=store.state
      if loaded.status=='matched' then
        local restored,why=Store.restore(loaded.profile,current.house,c.stamp,current.name)
        if restored then store=restored; s=store.state; suspended=false; log('Exact native save checkpoint restored')
        else suspended=true; log('Checkpoint refused: '..tostring(why)) end
      elseif loaded.status=='new' then suspended=false; log('No existing checkpoint for exact save; new Living Hogwarts history')
      else suspended=true; log('Native checkpoint load suspended: '..loaded.status) end
    end
    if restart_pending then
      -- ClientRestart can be mounting/dismounting. Only keep a profile if the same
      -- live rider, identity, map and a short physical transition are established.
      if not (identity and current and identity.name==current.name and identity.house==current.house and Flight.same_rider_transition(last_snapshot,snap)) then
        reset_session('ClientRestart without verified riding transition',true)
      else
        restart_pending=false; Observe.reset(observer); Life.reset(life); Shared.reset(shared); Flight.reset(flight); Travel.reset(journey); if not C.broom_field_trips and not C.mount_field_trips then Field.reset(field) end; field_cache={map=nil,id=nil,target=nil,wall=0}
        log('Verified same-rider transport transition')
      end
    end
    if snap and actor and actor~=snap.actor then reset_session('pawn changed',true) end
    if not snap and actor then reset_session('controlled pawn unavailable',true) end
    if current and (not identity or current.name~=identity.name or current.house~=identity.house) then
      if identity then reset_session('character identity changed') end
      identity=current
      local recovered=SaveSync.resume(saves,current,c,os.time())
      store=recovered or Store.new(identity.house); s=store.state
      if recovered then suspended=false; log('Same loaded character history preserved across world streaming') end
    elseif not current and identity then reset_session('identity unavailable',true) end
    last_clock=c; last_snapshot=snap; actor=snap and snap.actor or nil
    if C.experimental_magic_mastery or mastery.owned then
      Mastery.tick(mastery,Game.cooldown_view(),s,C.experimental_magic_mastery and identity~=nil and not suspended and not restart_pending and snap~=nil,Game.cooldown_write)
    end
    if (C.observe_lumos or lumos.owned) and identity and not suspended and not restart_pending then
      local v=Game.lumos_view(c,C.experimental_lumos_radius or lumos.owned~=nil)
      local e=Lumos.sample(lumos,s,v and v.safe==true and v or nil)
      if C.observe_lumos and e and commit(e) then notify('Практика Люмос: подтверждённое использование света') end
      Lumos.effect(lumos,s,v,Lumos.enabled(lumos,C) and v and v.safe==true,Game.lumos_radius)
    elseif lumos.owned then Lumos.release(lumos,Game.lumos_view(c,true),Game.lumos_radius); Lumos.reset(lumos) end
    if utility.pulse or utility.owned then
      local v=Game.revelio_view(nil,c)
      local e=Utility.pulse(utility,s,identity and not suspended and not restart_pending and v or nil,false)
      if C.observe_revelio and e then commit(e) end
      if utility.owned and (not utility.pulse or not v or v.safe~=true) then Utility.release(utility,v,Game.revelio_scale) end
    end
    if C.observe_disillusionment and identity and not suspended and not restart_pending then
      local e=Utility.sneak(utility,s,Game.disillusionment_view(snap)); if e then commit(e) end
    else utility.stealth=nil end
    Repair.expire(repair,c,os.time())
    local msg=Core.tick(s,c)
    if msg then notify(msg) end
    if identity and not suspended then
      if home.pending then local e=Home.poll(home,c,snap,os.time()); if e then commit(e) end end
      if dialogue.pending then local result=Dialogue.poll(dialogue,c,Game.current_dialogue(),os.time()); if result then log('Native dialogue asset: '..result) end end
      if C.experimental_native_conversation_entries and next(C.native_conversation_entries or {}) and not restart_pending then
        local result=Dialogue.expose(dialogue,os.time(),function(attempted) return Game.native_conversation_candidate(C,attempted) end,Game.register_native_conversation)
        if result then log('Native conversation registration: '..result) end
      end
      if (#quest_commands>0 or #quest_conditions>0) and not restart_pending and not saves.load then
        local ready=Game.current_dialogue()
        if ready and ready.ready==true then
          local status,mission=QuestRequests.poll(quest_requests,quest_commands,Game.native_quest_request_view,Game.native_quest_request_claim,function(req)
            if req.linked==true and s.quest_links[req.mission:lower()] then return false end
            local accepted,source=execute_native_request(req,c,snap)
            if not accepted then return false end
            if req.linked~=true then return true end
            local link=QuestLinks.event(s,c,req,source,course.ticket)
            if link and commit(link) then return true end
            if req.kind=='broom_course' then BroomCourse.reset(course) end
            return false
          end,Game.native_quest_request_finish)
          if status then log('Native quest request '..status..': '..tostring(mission)) end
          NativeQuests.observe(native_quests,quest_conditions,c,os.time(),Game.native_quest_view)
          NativeQuests.queue_links(native_quests,quest_conditions,s,Game.native_quest_view)
          local result,mission=NativeQuests.dispatch(native_quests,Game.native_quest_view,Game.native_quest_complete,function(spec)
            local e=QuestLinks.dispatch(s,c,spec); return e~=nil and commit(e)
          end)
          if result then log('Native quest condition '..result..': '..mission) end
        end
      end
      if native_flow.pending then
        local req=NativeFlow.poll(native_flow,c,Game.current_dialogue(),current,os.time())
        if req and not restart_pending and not suspended then
          execute_native_request(req,c,snap)

        end
      end
    end
    if station_prompt.owned or (C.experimental_native_station_prompts and next(C.native_station_prompts or {})) then
      StationPrompt.tick(station_prompt,identity~=nil and not suspended and not restart_pending and C.experimental_native_station_prompts==true,os.time(),function() return Game.station_prompt_select(C) end,Game.station_prompt_read,Game.station_prompt_write)
    end
    if C.experimental_furniture and identity and not suspended and (furniture.request or furniture.owned) then
      local msg=Furniture.poll(furniture,Game.furniture_view(),os.time()); if msg then notify(msg) end
    end
    if C.observe_bed_sleep and identity and not suspended and not restart_pending then
      local v=Game.sleep_view(snap)
      local e=Sleep.sample(sleep,v)
      if e and commit(e) and C.experimental_sleep_recovery and store.path and not store.locked then
        local result=Game.sleep_recover(snap)
        if result.healed then notify('Сон восстановил здоровье: +'..string.format('%.1f',result.healed))
        elseif result.attempted then log('Native sleep healing requested; unexpected readback, no retry') end
      end
      if C.experimental_furniture and not furniture.request and Sleep.wake(sleep,v,furniture.owned,C.experimental_morning_wake) then
        notify(Furniture.press(furniture,Game.furniture_view(),nil,os.time(),function() return false end,Game.furniture_leave))
      end
    else Sleep.reset(sleep) end
    if C.experimental_world_event_routes then EventRoutes.prune(event_routes,c,snap) end
    if C.broom_courses and course.ticket then
      local v=snap
      if v and v.travel=='broom' then v=Game.course_snapshot(v) end
      if not identity or suspended or restart_pending then BroomCourse.reset(course)
      else
        local result=BroomCourse.poll_ticket(course,v,Game.landmark,s.broom_records,os.time())
        if result=='started' then notify(BroomCourse.hint(course,v) or 'Полёт начат') end
      end
    end
    if C.broom_courses and course.run then
      local v=identity and not suspended and not restart_pending and Game.course_snapshot(snap) or nil
      local target=BroomCourse.current(course)
      local live=v and target and BroomCourse.arrival_candidate(course,v) and Game.landmark(v.map,target.id) or nil
      local e,msg=BroomCourse.sample(course,v,live,store.count+1)
      if e then commit(e) elseif msg then notify(msg) end
      if course.run and v and (not course.run.last_hint or v.wall-course.run.last_hint>=8 or msg) then
        course.run.last_hint=v.wall; local hint=BroomCourse.hint(course,v); if hint then notify(hint) end
      end
    end
    if C.npc_life and identity and not suspended then
      for _,e in ipairs(NPC.completions(s,c)) do commit(e) end
      if snap and snap.travel=='foot' and snap.combat==false and snap.asleep==false and (C.observe_npc_routines or NPC.has_active_meeting(s,c)) then
        if NPC.scan_due(people,snap) then
          NPC.update(people,snap,Game.nearby_npcs(snap,s.relationships,C))
          if C.persistent_npc_routines then for _,e in ipairs(Routines.events(s,people,snap)) do commit(e) end end
        end
        for _,msg in ipairs(NPC.alerts(people,s,snap,C)) do notify(msg) end
        if C.experimental_meeting_greetings then
          local npc=NPC.greeting_candidate(people,s,snap,C.greeting_npcs)
          if npc and Greetings.auto(greetings,c,npc,C.greeting_npcs,os.time(),Game.greet_npc) then log('Native planned-meeting greeting request accepted: '..npc..'; reaction unconfirmed') end
        end
      end
    end
    if C.observe_teachers and identity and not suspended and not restart_pending and not s.academy.completed then
      Teacher.sample(teacher,Game.teacher_view(snap,Core.active(c,s),C))
    else Teacher.reset(teacher) end
    if C.school_assessments and identity and not suspended and not s.academy.completed then
      local l=Core.active(c,s)
      if l then local e=Classwork.grade(s,c,l[3]); if e then commit(e) end end
    end
    if C.academic_programme and identity and not suspended then
      local e=Terms.advance(s,c); if e then commit(e) end
    end
    if C.daily_contracts and identity and not suspended then
      for _,e in ipairs(Contracts.completions(s,c)) do commit(e) end
    end
    if C.repair_jobs and identity and not suspended then local e=RepairJobs.recover(s,c); if e and commit(e) then notify('Подтверждённое восстановление зачтено | заработано 25 монет') end end
    if C.weekly_projects and identity and not suspended then
      for _,e in ipairs(Projects.completions(s,c)) do commit(e) end
    end
    if C.care_jobs and identity and not suspended then local e=CareJobs.done(s,c); if e and commit(e) then notify('Уход за существом завершён | заработано 30 монет') end end
    if C.practical_assignments and identity then
      local e=Magic.assignment(c,Core.active(c,s)); if e and not s.seen[e.id] then commit(e) end
    end
    for _,e in ipairs(Observe.sample(observer,snap,C,s)) do commit(e) end
    if C.observe_flight and identity and not suspended then
      local e=Flight.sample(flight,snap,store.count+1); if e then commit(e) end
    else Flight.reset(flight) end
    if C.observe_journeys and identity and not suspended and not restart_pending and not store.locked and (s.journey_daily[c.day] or 0)<6 then
      local v=Game.travel_snapshot(snap)
      if v and v.travel=='mount' and not C.observe_mount_journeys then v=nil end
      local rows=Travel.due(journey,v) and Game.landmarks(v.map) or nil
      local e=Travel.sample(journey,v,rows,store.count+1)
      if e and commit(e) then log('Verified journey: '..e.subject..' -> '..e.spell..' | '..e.amount..' m') end
    else Travel.reset(journey) end
    if C.experimental_npc_activities and identity and not suspended and not restart_pending and store.path and not store.locked then
      local pending_task=npc_activities.pending
      if pending_task then
        local view=snap and Game.npc_activity_view(pending_task.entry.npc,snap.map)
        local result=NPCActivities.poll(npc_activities,snap,view)
        if result and NPCActivities.confirm(npc_activities,result,commit(result)) then log('Native student station occupation verified: '..result.npc) end
      elseif not companion.pending and not companion.owned and NPCActivities.due(npc_activities,snap) then
        local entries={}; for _,e in ipairs(C.npc_daily_activities or {}) do entries[#entries+1]=e end
        if C.experimental_npc_auto_leisure then
          local plan=NPCActivities.auto_plan(s,c,C.npc_activity_students,C.npc_auto_station_actions,snap and snap.station and snap.station.kind)
          if plan or (not Core.active(c,s) and not NPC.has_active_meeting(s,c)) then
            for _,e in ipairs(Game.npc_leisure_entries(snap,C,plan)) do entries[#entries+1]=e end
          end
        end
        local e=NPCActivities.select(npc_activities,s,snap,entries,C.npc_activity_students)
        if e then
          local target=Game.npc_activity_preflight(snap,e)
          if not target then NPCActivities.defer(npc_activities,e,snap.wall)
          else
            local intent=NPCActivities.intent(e,snap)
            if intent and commit(intent) then
              local accepted=Game.npc_activity_dispatch(snap,e,target)
              NPCActivities.result(npc_activities,e,snap,target,accepted)
              log('Native student station task: '..e.npc..' | request '..(accepted and 'accepted' or 'not confirmed')..'; no retry')
            end
          end
        end
      end
    else NPCActivities.reset(npc_activities) end
    if C.observe_stations and identity and not suspended then
      if C.npc_life and snap and snap.station and not snap.station.partner then
        local target=NPC.station_partner(s,c,snap.station.kind)
        local expected=target and NPCActivities.partner(npc_activities,snap,target)
        local match=target and Game.station_meeting(snap,target,expected)
        if match then snap.station.partner=match.id; snap.station.partner_key=match.key; snap.station.planned=true end
      end
      for _,e in ipairs(StationLife.sample(station_life,snap)) do commit(e) end
    else StationLife.reset(station_life) end
    if C.observe_life and identity and not suspended then
      for _,e in ipairs(Life.sample(life,snap)) do commit(e) end
      if C.shared_practice then Shared.sample(shared,snap) else Shared.reset(shared) end
    else Life.reset(life); Shared.reset(shared) end
    if C.field_trips and snap and identity and not suspended then
      local t=Field.active(s,c)
      if t and Field.map_id(snap.map)==t.map then
        local now=os.time()
        if field_cache.map~=snap.map or field_cache.id~=t.target or now-field_cache.wall>=10 or now<field_cache.wall then
          field_cache={map=snap.map,id=t.target,target=Game.landmark(snap.map,t.target),wall=now}
        end
        local target=field_cache.target
        local live=false
        if Field.arrival_candidate(t,snap,target) then target=Game.landmark(snap.map,t.target); live=target~=nil end
        local field_snap=snap
        if C.broom_field_trips and snap.travel=='broom' then field_snap=Game.course_snapshot(snap); if field_snap then field_snap.air_safe=true end
        elseif C.mount_field_trips and snap.travel=='mount' then field_snap=Game.travel_snapshot(snap) end
        local e=Field.sample(field,t,field_snap,target,live,C.broom_field_trips,C.mount_field_trips)
        if not e and field_snap and (field_snap.travel=='broom' or field_snap.travel=='mount') and t.activity=='solo' and (not field_cache.hint_wall or now-field_cache.hint_wall>=10 or now<field_cache.hint_wall) then
          local hint=Field.hint(t,field_snap,target)
          if hint then field_cache.hint_wall=now; notify(hint) end
        end
        if e then
          local completed=commit(e); Field.reset(field)
          if completed and C.school_expeditions and C.auto_expedition_legs and t.chain and (s.field_counts[c.day] or 0)<3 then
            local next_e,msg,next_target=Field.next_leg(s,c,snap,Game.landmarks(snap.map),store.count+1,t,C.broom_field_trips,C.mount_field_trips)
            if next_e and commit(next_e) then
              field_cache={map=snap.map,id=next_target.id,target=next_target,wall=os.time()}
              -- No automatic waypoint: existing quests and user navigation remain untouched.
            elseif msg then notify(msg) end
          end
        end
      else Field.reset(field) end
    else Field.reset(field) end
    if (C.experimental_companion_actions or C.experimental_meeting_companions) and (companion.pending or companion.owned) then
      local msg=Companion.poll(companion,Game.companion_context(nil,false),os.time()); if msg then notify(msg) end
    end
    if C.experimental_meeting_companions and not npc_activities.pending and identity and not suspended and not restart_pending and snap and snap.travel=='foot' and snap.combat==false and snap.asleep==false then
      local rows=NPC.fresh(people,snap) and people.list or {}
      local now=os.time()
      local station_plan=C.experimental_npc_activities and store.path and not store.locked and NPCActivities.holds_meeting(s,c,C.npc_daily_activities,C.npc_activity_students,C.experimental_npc_auto_leisure and C.npc_auto_station_actions or false)
      local req=MeetingCompanion.step(meeting_companion,s,c,companion,rows,C.meeting_companion_npcs,now,C.npc_life and not station_plan)
      if req then
        local context=Game.companion_context(req.action=='join' and req.npc or nil,true,true)
        if context and context.safe==true and context.forced==false and context.disabled==false and (req.action=='leave' or (context.any==false and context.primary==nil and context.target==req.npc and context.unlocked and context.unlocked[req.npc])) then
          local accepted,msg=Companion.request(companion,context,req.npc,now,Game.companion_dispatch)
          MeetingCompanion.result(meeting_companion,req,accepted,now)
          if accepted then notify(msg) end
        else MeetingCompanion.defer(meeting_companion,req,now) end
      end
    end
  end)
  if not ok then errors=errors+1; if errors<=3 then log('clock unavailable: '..tostring(err)) end else errors=0 end
end
local function in_thread(fn)
  if pending then return end
  pending=true
  local ok,err=pcall(ExecuteInGameThread,function() pending=false; safe('game thread',fn) end)
  if not ok then pending=false; log(err) end
end
local function status()
  local c=clock(); if not c then log('No loaded character / scheduler'); return end
  local l=Core.active(c,s)
  local n,offset=Core.next_lesson(c,s)
  local text=string.format('%s %02d:%02d',c.date,math.floor(c.minute/60),c.minute%60)
  if l then text=text..' | '..l[4] elseif n then text=text..string.format(' | %s %02d:%02d (+%d дн.)',n[4],math.floor(n[1]/60),n[1]%60,offset) end
  if C.observe_life and not l then text=text..' | '..Life.period(c) end
  if identity and C.observe_meals then
    local n=0; for _,p in ipairs({'breakfast','lunch','dinner','snack'}) do n=n+(s.meal_periods[c.day..':'..p] or 0) end
    text=text..' | Приёмы пищи сегодня: '..n
  end
  if identity and C.observe_flight then text=text..' | Полёты: '..s.flight.metres..' м' end
  local explored=0 for _ in pairs(s.explored) do explored=explored+1 end
  notify(text..(identity and (' | Баллы: '..s.points[s.house]..' | Участки: '..explored) or ' | Профиль персонажа не определён'))
end
local function key(k,fn,modified)
  if not C.developer_shortcuts then return end
  if Key and Key[k] then safe('key '..k,function()
    if modified then
      if ModifierKey and ModifierKey.CONTROL then RegisterKeyBind(Key[k],{ModifierKey.CONTROL},function() in_thread(fn) end) end
    else RegisterKeyBind(Key[k],function() in_thread(fn) end) end
  end) end
end
key('F10',status)
if C.experimental_lumos_radius and C.lumos_manual_mode then
  key('L',function()
    local current=Game.identity()
    if not identity or suspended or restart_pending or not current or current.name~=identity.name or current.house~=identity.house then return end
    local c=clock(); local v=c and Game.lumos_view(c,true)
    if not v or v.active~=true or v.safe~=true or Lumos.rank(s)==0 then return end
    local enabled=Lumos.toggle(lumos)
    Lumos.effect(lumos,s,v,enabled,Game.lumos_radius)
    notify(enabled and (lumos.owned and 'Усиленный Люмос: радиус подтверждён' or 'Усиление Люмос недоступно') or 'Обычный Люмос: запрос восстановления радиуса')
  end,true)
end
if C.experimental_food_use and C.observe_inventory then
  local last_food_use=nil
  key('F1',function()
    local current=Game.identity()
    if not identity or suspended or restart_pending or not current or current.name~=identity.name or current.house~=identity.house then return end
    local now=os.time()
    if last_food_use and now-last_food_use<5 and now>=last_food_use then return end
    last_food_use=now
    if Game.use_food(C) then log('Native food use requested; only verified inventory debit will be recorded')
    else notify('Выбранная еда недоступна') end
  end)
end
if C.experimental_furniture then
  key('F3',function()
    local current=Game.identity()
    if not identity or suspended or restart_pending or not current or current.name~=identity.name or current.house~=identity.house then return end
    local view=Game.furniture_view()
    local target=not furniture.owned and not furniture.request and Game.furniture_select(C) or nil
    notify(Furniture.press(furniture,view,target,os.time(),function(t) return Game.furniture_enter(C,t) end,Game.furniture_leave))
  end)
end
if C.experimental_home_wait then
  key('F2',function()
    local c=clock(); local current=Game.identity()
    if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local _,msg=Home.request(home,c,Game.own_bed(),os.time(),Game.wait_until_morning); notify(msg)
  end,false)
end
if C.npc_life then
  key('F5',function()
    if not identity or suspended or restart_pending then return end
    meeting_activity=NPC.next_activity(meeting_activity)
    notify('Тип личного плана: '..NPC.activity_labels[meeting_activity]..' | Ctrl+F10 — запланировать')
  end)
  key('F10',function()
    local c=clock(); local current=Game.identity(); local r=life.recent
    if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house or not r or c.stamp-r.stamp<0 or c.stamp-r.stamp>5 then return end
    local e=NPC.plan(s,c,r.npc,meeting_activity,C.persistent_npc_routines); if e then commit(e) else notify('Нет доступного личного плана встречи на сегодня') end
  end,true)
  if C.developer_shortcuts and Key and Key.F10 and ModifierKey and ModifierKey.SHIFT then safe('meeting cancel key',function()
    RegisterKeyBind(Key.F10,{ModifierKey.SHIFT},function() in_thread(function()
      local c=clock(); local current=Game.identity()
      if not c or not current or not identity or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
      local r=life.recent; local npc=r and c.stamp>=r.stamp and c.stamp-r.stamp<=5 and r.npc or nil
      if not npc then
        for _,t in pairs(s.meetings) do
          if t.day==c.day and t.status=='planned' and not t.evidence and c.minute<=t.finish then
            if npc then notify('Несколько планов: сначала поговори с нужным знакомым'); return end; npc=t.npc
          end
        end
      end
      local e=npc and NPC.cancel(s,c,npc)
      if e then commit(e) else notify('Нет подходящей незавершённой встречи') end
    end) end)
  end) end
  if C.experimental_npc_navigation then
    key('F8',function()
      local c=clock(); local current=Game.identity()
      if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
      local snap=Game.snapshot(c,C)
      if not snap or snap.travel~='foot' or snap.combat~=false or snap.asleep~=false then return end
      NPC.update(people,snap,Game.nearby_npcs(snap,s.relationships,C))
      local target,msg=NPC.route_candidate(people,s,snap)
      if not target then notify(msg); return end
      if Game.npc_route(snap.map,target.id) then
        notify('Маршрут к текущему месту: '..((C.npc_labels or {})[target.id] or target.id))
      else notify('Маршрут недоступен: знакомый занят, сменил место или уже есть другой путь') end
    end,false)
  end
end
if C.daily_contracts or C.weekly_projects or C.care_jobs then
  key('F1',function()
    local c=clock(); local current=Game.identity()
    if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local n,p=0,0
    if C.care_jobs and C.observe_beasts then
      local job=s.care_jobs[c.day]
      if not job or job.status=='open' then
        local rows=Game.care_job_targets()
        if not job then
          local e,target=CareJobs.choose(s,c,rows)
          if e and commit(e) then job=s.care_jobs[c.day]; notify('Поручение смотрителя: покорми и вычеши '..target.species..' #'..target.uid) end
        end
        if job then notify(CareJobs.hint(job,rows) or 'Выбранное существо сейчас не обнаружено рядом') end
      end
    end
    if C.daily_contracts then for _,e in ipairs(Contracts.offers(s,c,C)) do if commit(e) then n=n+1 end end end
    if C.weekly_projects then for _,e in ipairs(Projects.offers(s,c,C)) do if commit(e) then p=p+1 end end end
    if n+p>0 then notify('Новые задания: '..n..' | Проекты на неделю: '..p..' | Дневник Ctrl+F4')
    else notify('Текущие задания и проекты — в дневнике Ctrl+F4') end
  end,true)
end
local function open_guide()
  local c=clock(); local current=Game.identity()
  if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
  local snap=Game.snapshot(c,C)
  if C.npc_life and snap and snap.travel=='foot' and snap.combat==false and snap.asleep==false and not NPC.fresh(people,snap) then NPC.update(people,snap,Game.nearby_npcs(snap,s.relationships,C)) end
  local p,i=Guide.next(s,c,identity,C,guide_index,C.npc_life and NPC.lines(people,snap,C) or nil,Game.wallet(C))
  local result=C.native_guide and Game.show_guide(p.title,p.body) or 'unavailable'
  if result=='busy' then return end
  guide_index=i
  if result~='shown' then log(p.title..'\n'..p.body); notify(p.title..' | Полная страница в UE4SS.log') end
end
key('F4',open_guide,true)
if C.broom_courses then
  key('F4',function()
    local c=clock(); local current=Game.identity()
    if not c or not current or not identity or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    if course.run then BroomCourse.reset(course); notify('Учебный полёт отменён'); return end
    if (s.broom_courses[c.day] or {}).count==3 then notify('Три учебных полёта сегодня уже завершены'); return end
    local v=Game.course_snapshot(Game.snapshot(c,C))
    if not v then notify('Нужна управляемая метла вне боя'); return end
    local landmarks=Game.landmarks(v.map)
    if not BroomCourse.start_race(course,v,landmarks,s.broom_records) and not BroomCourse.start(course,v,landmarks) then notify('Для маршрута нужны три доступных ориентира поблизости'); return end
    notify(BroomCourse.hint(course,v) or 'Учебный полёт начат')
  end,false)
end
if C.developer_shortcuts and C.gamepad_guide and C.gamepad_guide.enabled then
  if not Input.validate(C.gamepad_guide) then log('Invalid gamepad journal chord; disabled')
  else
    local guide_pending=false
    LoopAsync(120,function()
      if not guide_pending then
        guide_pending=true
        local ok=pcall(ExecuteInGameThread,function()
          guide_pending=false
          local v
          if identity and not suspended and not restart_pending then v=Game.gamepad_chord(C.gamepad_guide.keys) end
          if Input.sample(guide_input,v and v.a,v and v.b,C.gamepad_guide.hold,v~=nil) then safe('gamepad guide',open_guide) end
        end)
        if not ok then guide_pending=false end
      end
      return false
    end)
  end
end
if C.field_trips then
  key('F5',function()
    local c=clock(); local current=Game.identity()
    if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local t=Field.active(s,c)
    if t then
      local snap=Game.snapshot(c,C)
      if C.experimental_field_navigation and snap and snap.travel=='foot' and snap.combat==false and snap.asleep==false and Field.map_id(snap.map)==t.map and Game.field_route(snap.map,t.target) then
        notify('Игровой маршрут к текущему ориентиру установлен')
      else
        local v=snap and Game.travel_snapshot(snap)
        local hint=v and Field.hint(t,v,Game.landmark(v.map,t.target))
        notify((hint or 'Активное поручение: '..t.target)..' | Ctrl+F3 — отменить')
      end
      return
    end
    local snap=Game.snapshot(c,C)
    if not snap then return end
    if C.broom_field_trips and snap.travel=='broom' then snap=Game.course_snapshot(snap); if not snap then return end; snap.air_safe=true
    elseif C.mount_field_trips and snap.travel=='mount' then snap=Game.travel_snapshot(snap); if not snap then return end end
    local e,msg,target=Field.offer(s,c,snap,Game.landmarks(snap.map),store.count+1,C.school_expeditions,C.broom_field_trips,C.mount_field_trips)
    if not e then notify(msg); return end
    if commit(e) then
      Field.reset(field); field_cache={map=snap.map,id=target.id,target=target,wall=os.time()}
      if snap.travel=='broom' or snap.travel=='mount' then
        local hint=Field.hint(s.field_trip,snap,target); if hint then notify(hint) end
      elseif C.experimental_field_navigation then
        if Game.field_route(snap.map,target.id) then notify('Игровой маршрут к ориентиру установлен') else log('Existing route or unavailable navigation; not overridden') end
      end
    end
  end,true)
  key('F3',function()
    local c=clock(); if c and identity then local e=Field.cancel(Field.active(s,c),c,store.count+1); if e then commit(e); Field.reset(field) end end
  end,true)
end
if C.school and C.school.experimental_navigation then
  key('F7',function()
    local c=clock(); local current=Game.identity()
    if not c or not current or not identity or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local l=Core.active(c,s) or Core.next_lesson(c,s)
    local snap=Game.snapshot(c,C)
    if not l or not snap or snap.travel~='foot' or snap.combat~=false or snap.asleep~=false then return end
    local target=Zones.anchor(l[3],Game.landmarks(snap.map),C.school.anchor_labels)
    if not target then notify('Точный ориентир кабинета не обнаружен'); return end
    if Game.field_route(snap.map,target.id) then notify('Маршрут к кабинету: '..l[4])
    else notify('Маршрут недоступен или уже выбран другой путь') end
  end,false)
end
key('F7',function()
  local c=clock(); local current=Game.identity()
  if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
  if s.academy.completed then
    local n=0; for _,e in ipairs(Magic.advanced(s,c,C)) do if commit(e) then n=n+1 end end
    notify(n>0 and ('Свободные практикумы: '..n) or 'Практикумы — в дневнике Ctrl+F4')
  elseif C.academic_programme and not s.academy.start then local e=Terms.start(s,c); if e then commit(e) end
  elseif C.academic_programme then for _,line in ipairs(Terms.lines(s,c)) do log(line) end; notify('Учебная программа — в дневнике Ctrl+F4')
  else notify(School.status(s,c)) end
end,true)
if C.experimental_npc_greetings then
  key('F6',function()
    local c=clock(); local current=Game.identity()
    if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local _,msg=Greetings.request(greetings,c,life.recent,C.greeting_npcs,os.time(),Game.greet_npc)
    notify(msg)
  end)
end
if C.experimental_conversation_actions or C.experimental_dialogue_assets then
  key('F6',function()
    local c=clock(); local current=Game.identity(); local r=life.recent
    if not c or not identity or not current or suspended or identity.name~=current.name or identity.house~=current.house or not r or c.stamp<r.stamp or c.stamp-r.stamp>5 then return end
    local entry=C.experimental_dialogue_assets and Dialogue.select((C.dialogue_assets or {})[r.npc],s,c,r.npc)
    if entry then
      local asset=Game.dialogue_asset(r.npc,entry)
      if asset and Dialogue.request(dialogue,c,r.npc,asset,os.time(),Game.start_dialogue_asset) then log('Native dialogue asset requested') else notify('Диалоговый ассет сейчас недоступен') end
    elseif C.experimental_conversation_actions and Game.begin_conversation(C.conversation_npcs or {},r.npc) then log('Native conversation interaction accepted') else notify('Сейчас беседа недоступна') end
  end,true)
end
if C.experimental_companion_actions or C.experimental_meeting_companions then
  key('F8',function()
    local c=clock(); local current=Game.identity()
    if not c or not identity or not current or suspended or current.name~=identity.name or current.house~=identity.house then return end
    local r=life.recent
    local recent=r and c.stamp>=r.stamp and c.stamp-r.stamp<=5 and r.npc or nil
    if npc_activities.pending then notify('Сейчас ожидается завершение занятия NPC'); return end
    MeetingCompanion.manual(meeting_companion)
    local context=Game.companion_context(recent,true)
    local _,msg=Companion.request(companion,context,recent,os.time(),Game.companion_dispatch)
    notify(msg)
  end,true)
end
if C.repair_jobs and C.observe_repairs then
  key('F12',function()
    local c=clock(); local current=Game.identity()
    if not c or not current or not identity or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local proof=RepairJobs.recover(s,c)
    if proof and commit(proof) then notify('Подтверждённое восстановление зачтено | заработано 25 монет') end
    local job=RepairJobs.current(s,c)
    local route=s.repair_routes[c.day]
    if not job and route and route.count>=2 then notify('Три поручения по восстановлению сегодня выполнены'); return end
    local rows=Game.repair_job_targets(c)
    if not job then
      local e,target=RepairJobs.choose_next(s,c,rows)
      if not e then notify('Нет подтверждённых повреждённых предметов поблизости'); return end
      if not commit(e) then return end
      job=RepairJobs.current(s,c)
      notify('Поручение: восстановить обнаруженный предмет в '..math.floor(target.distance)..' м обычным Репаро')
    end
    local hint=RepairJobs.hint(job,rows)
    if hint then notify(hint) else notify('Выбранный предмет сейчас не обнаружен поблизости') end
    if C.experimental_repair_job_navigation then
      if Game.repair_job_route(c,job) then notify('Маршрут к повреждённому предмету') else notify('Предмет или свободный маршрут сейчас недоступны') end
    end
  end,false)
end
key('F12',function()
  if not identity then return end
  if C.experimental_native_wages then
    local c=clock(); local current=Game.identity()
    if not c or not current or suspended or restart_pending or store.locked or not store.path or current.name~=identity.name or current.house~=identity.house then notify('Для выплаты нужен активный сохранённый профиль'); return end
    local _,msg=Wages.claim(s,c,Game.wage_view(C),commit,function(view,amount) return Game.wage_credit(C,view,amount) end,clock,function(view,amount) return Game.wage_preflight(C,view,amount) end)
    notify(msg); return
  end
  notify(string.format('Мастерство: зельевар %d | травник %d | торговец %d',Core.career_rank(s,'potions'),Core.career_rank(s,'herbology'),Core.career_rank(s,'trade')))
end,true)
if C.experimental_world_event_routes then
  key('F9',function()
    local c=clock(); local current=Game.identity()
    if not c or not current or not identity or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local snap=Game.snapshot(c,C)
    local target=EventRoutes.choose(event_routes,c,snap,Game.event_locations())
    if not target then notify('Поблизости нет недавно загруженного и подтверждённого события'); return end
    if Game.event_route(target) then notify('Маршрут к наблюдавшемуся событию: '..target.id) else notify('Событие недоступно или уже выбран другой маршрут') end
  end,false)
end
key('F9',function()
  local c=clock(); if c then Game.diagnostic(c,C,log) end
end,true)
if C.experimental_teacher_dialogue then
  key('F11',function()
    local c=clock(); local current=Game.identity()
    if not c or not current or not identity or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house or dialogue.pending then return end
    local v=Game.teacher_view(Game.snapshot(c,C),Core.active(c,s),C)
    local entry=v and (C.teachers or {})[v.subject]
    local asset=entry and v.distance<=3 and Game.dialogue_asset(v.npc,entry.dialogue)
    if not asset or not Dialogue.request(dialogue,c,v.npc,asset,os.time(),Game.start_dialogue_asset) then notify('Учебный диалог сейчас недоступен'); return end
    log('Native teacher conversation requested; awaiting observed start')
  end,false)
end
key('F11',function()
  if not C.profile_path then log('No explicit profile configured'); return end
  local c=clock(); local current=Game.identity()
  if not c or not current then log('Load a character with a known identity first'); return end
  local loaded,err=Store.open(C.profile_path,current.house,c.stamp,current.name)
  if not loaded then log('Profile refused: '..tostring(err)); return end
  release_mastery()
  if lumos.owned then Lumos.release(lumos,Game.lumos_view(c,true),Game.lumos_radius) end; Lumos.reset(lumos); Lumos.reset_mode(lumos)
  if utility.owned then Utility.release(utility,Game.revelio_view(nil,c),Game.revelio_scale) end; Utility.reset(utility)
  store=loaded; s=store.state; identity=current; suspended=false; Observe.reset(observer); Activities.reset(work); Life.reset(life); Companion.reset(companion); MeetingCompanion.reset(meeting_companion); Sleep.reset(sleep); BroomCourse.reset(course); Teacher.reset(teacher); Beasts.reset(beasts); Meals.reset(meals); Shared.reset(shared); Economy.reset(economy); NPC.reset(people); NPCActivities.reset(npc_activities); Astronomy.reset(astronomy); Home.reset(home); World.reset(world); EventRoutes.reset(event_routes); Dialogue.reset(dialogue); NativeFlow.reset(native_flow); NativeQuests.reset(native_quests); QuestRequests.reset(quest_requests); Repair.reset(repair); StationLife.reset(station_life); Furniture.reset(furniture); Greetings.reset(greetings); Input.reset(guide_input); cast_debounce={}; SpellCooldown.reset(spell_cooldown)
  guide_index=0; meeting_activity='any'; Game.reset_guide()
  last_clock=c; last_snapshot=Game.snapshot(c,C); actor=last_snapshot and last_snapshot.actor or nil; restart_pending=false; Flight.reset(flight); Travel.reset(journey); Field.reset(field); field_cache={map=nil,id=nil,target=nil,wall=0}
  notify('Профиль Living Hogwarts подключён вручную')
end,true)
local registered={}
local function hook(path,fn,post)
  if registered[path] then return end
  local obj=StaticFindObject(path)
  if not valid(obj) then return end
  local ok,err
  if post then ok,err=pcall(RegisterHook,path,fn,post) else ok,err=pcall(RegisterHook,path,fn) end
  if ok then registered[path]=true; log('observing '..path) else log('hook unavailable: '..tostring(err)) end
end
local function lifecycle()
  hook('/Script/Phoenix.PhoenixGameInstance:LoadGame',function(ctx,slot,index)
    safe('native load slot',function()
      local name=Game.text(slot:get()); local i=index:get()
      release_mastery()
      if SaveSync.enabled(saves) then SaveSync.begin_load(saves,name,i,os.time()); suspended=true end
      if name and type(i)=='number' then log('Native load requested: slot='..name..' index='..i) end
    end)
  end)
  hook('/Script/Phoenix.SaveManager:ExecutePreGameSave',function()
    safe('native save pre',function()
      if not SaveSync.enabled(saves) or not identity or suspended or restart_pending or saves.load or store.path then return end
      local current=Game.identity()
      if not current or current.name~=identity.name or current.house~=identity.house then return end
      local ok,why=SaveSync.pre_save(saves,Store.serialize(store,identity.name),os.time()); if not ok then log('Checkpoint skipped: '..tostring(why)) end
    end)
  end)
  hook('/Script/Phoenix.SaveManager:ExecutePostGameSave',function() end,function()
    safe('native save post',function()
      if not saves.saving then return end
      local ok,why=SaveSync.post_save(saves,os.time()); log('Native save checkpoint: '..tostring(why))
    end)
  end)
  hook('/Script/Phoenix.SaveManager:ExecutePreGameLoad',function()
    if SaveSync.enabled(saves) then SaveSync.unknown_load(saves,os.time()); suspended=true end
  end)
  hook('/Script/Phoenix.SaveManager:ExecutePostGameLoad',function() end,function()
    if SaveSync.enabled(saves) then SaveSync.unknown_load(saves,os.time()); SaveSync.confirm_load(saves); suspended=true end
  end)
  hook('/Script/Engine.PlayerController:ClientRestart',function()
    release_mastery(); SpellCooldown.reset(spell_cooldown)
    restart_pending=true
  end)
  hook('/Script/Phoenix.Biped_Player:OnSaveGameLoaded',function(ctx)
    safe('load lifecycle',function() if Game.same_player(ctx:get()) then reset_session('OnSaveGameLoaded'); if SaveSync.enabled(saves) then SaveSync.unknown_load(saves,os.time()); SaveSync.confirm_player(saves); suspended=true end end end)
  end)
  saves.guard=registered['/Script/Phoenix.PhoenixGameInstance:LoadGame']==true and registered['/Script/Phoenix.SaveManager:ExecutePreGameLoad']==true and registered['/Script/Phoenix.SaveManager:ExecutePostGameLoad']==true and registered['/Script/Phoenix.Biped_Player:OnSaveGameLoaded']==true
end
local function finish_assignment(c,subject)
  local done=Magic.completion(s,c,subject)
  if done and commit(done) then
    local q=School.qualification(s,c,subject); if q then commit(q) end
  end
end
local function shared_result(c,subject,token)
  if not C.shared_practice then return end
  local snap=Game.snapshot(c,C); Shared.sample(shared,snap)
  local e=Shared.result(shared,c,subject,token,os.time()); if e then commit(e) end
end
local function beast_event(e)
  if not e or not identity or suspended then return end
  local c=clock(); if c and commit(Beasts.event(e,c)) then shared_result(c,'beasts',e.npc); finish_assignment(c,'beasts') end
end
local function spell_event(kind,obj,target)
  if suspended or not identity then return end
  local raw=Game.spell(obj); if not raw then return end
  local m=Magic.resolve(raw)
  if not m then
    local k='unknown:'..raw
    if not cast_debounce[k] then cast_debounce[k]=os.time(); log('Unclassified player spell: '..raw) end
    return
  end
  if kind=='spell' and m.subject=='beasts' then
    if C.observe_beasts then beast_event(Beasts.effect(target,m.spell,Game)) end
    return -- care is tied to a real sanctuary creature; generic spell success is insufficient
  end
  local c=clock(); if not c then return end
  local k=c.day..':'..m.spell
  local now=os.time(); local key=kind..':'..m.spell
  if cast_debounce[key] and now-cast_debounce[key]<2 then return end
  cast_debounce[key]=now
  local count=kind=='spell' and s.spells or s.practice
  local n=(count[k] or 0)+1
  local ok=commit{id=kind..':'..k..':'..n,kind=kind,day=c.day,minute=c.minute,spell=m.spell,subject=m.subject}
  if ok and C.experimental_individual_cooldowns and not C.experimental_magic_mastery then
    local entry=(C.individual_cooldowns or {})[m.spell]
    if entry then
      local v=Game.spell_cooldown_view(obj)
      if v and v.profile==identity.house..':'..identity.name then
        if kind=='practice' then SpellCooldown.start(spell_cooldown,m.spell,v,c,now,Mastery.rank(s.mastery[m.spell]))
        elseif kind=='spell' then
          local req=SpellCooldown.plan(spell_cooldown,m.spell,v,c,now,entry)
          if req then
            local result=Game.adjust_spell_cooldown(obj,req)
            if SpellCooldown.result(spell_cooldown,req,result.before,result.after,result.attempted) then log('Verified native individual cooldown adjustment: '..m.spell)
            elseif result.attempted then log('Individual cooldown blocked for session: '..m.spell..'; unexpected native readback') end
          end
        end
      end
    end
  end
  if ok and kind=='spell' then
    if m.spell~='avada_kedavra' and m.spell~='crucio' and m.spell~='imperio' then
      shared_result(c,m.subject,m.spell)
      finish_assignment(c,m.subject)
    end
  end
end
local function activity(e)
  if not e or not identity or suspended then return end
  local c=clock(); if not c then return end
  if commit(Activities.event(e,c,store.count+1)) and e.subject then
    shared_result(c,e.subject,e.reason)
    finish_assignment(c,e.subject)
  end
end
local function probes()
  if C.observe_repairs then
    hook('/Script/Phoenix.ObjectStateInfo:Repair',function(ctx,instigator)
      safe('repair before',function()
        local c=clock()
        local v=identity and not suspended and not restart_pending and Game.repair_view(ctx:get(),c) or nil
        local player=v~=nil and safe('repair instigator',function() return Game.same_player(instigator:get()) end)==true
        Repair.before(repair,v,player)
      end)
    end,function(ctx)
      safe('repair after',function()
        local c=clock()
        local v=identity and not suspended and not restart_pending and Game.repair_view(ctx:get(),c) or nil
        local e=Repair.after(repair,v,c); if e then commit(e) end
      end)
    end)
    hook('/Script/Phoenix.RepairComponent:EntireRepairComplete',function(ctx)
      safe('repair completion',function()
        if not identity or suspended or restart_pending then return end
        local c=clock(); local e=Repair.complete(repair,Game.repair_component_view(ctx:get(),c),c)
        if e then commit(e) end
      end)
    end)
  end
  if C.experimental_world_event_routes then
    hook('/Script/Phoenix.WorldEventManager:OnWorldEventLoaded',function() end,function(ctx,location)
      safe('world event loaded',function()
        if identity and not suspended and not restart_pending and registered['/Script/Phoenix.WorldEventLocationActor:OnEventNaturalEnd'] and registered['/Script/Phoenix.WorldEventLocationActor:MarkEventAsCompleted'] then EventRoutes.loaded(event_routes,Game.event_location(location:get()),clock()) end
      end)
    end)
    hook('/Script/Phoenix.WorldEventLocationActor:OnEventNaturalEnd',function(ctx)
      safe('world event ended',function() EventRoutes.ended(event_routes,Game.event_end_identity(ctx:get())) end)
    end)
  end
  if C.observe_world_events or C.experimental_world_event_routes then
    hook('/Script/Phoenix.WorldEventLocationActor:MarkEventAsCompleted',function(ctx)
      safe('world event pre',function() if C.observe_world_events and identity and not suspended and not restart_pending then World.before(world,Game.world_event_context(ctx:get()),clock()) end end)
    end,function(ctx)
      safe('world event post',function()
        if C.experimental_world_event_routes then EventRoutes.ended(event_routes,Game.event_end_identity(ctx:get())) end
        if C.observe_world_events and identity and not suspended and not restart_pending then local e=World.after(world,Game.world_event_context(ctx:get()),clock()); if e then commit(e) end end
      end)
    end)
  end
  if C.observe_astronomy then
    hook('/Script/Phoenix.AstronomyMiniGameSolutions:SetupAstronomyMiniGameSolve',function(ctx,actor,poi)
      safe('astronomy setup',function()
        if identity and not suspended and not restart_pending then Astronomy.setup(astronomy,Game.astronomy_context(actor:get()),clock(),Game.item_id(poi:get())) end
      end)
    end)
    hook('/Script/Phoenix.AstronomyMiniGameSolutions:UpdateAstronomyMiniGameSolve',function() end,function(ctx,actor,solve,solved)
      safe('astronomy solved',function()
        if identity and not suspended and not restart_pending then
          local e=Astronomy.finish(astronomy,Game.astronomy_context(actor:get()),clock(),solved:get()); if e then commit(e) end
        end
      end)
    end)
  end
  if C.observe_beasts then
    hook('/Script/Phoenix.CreatureState:OnHarvestByproduct',function(ctx,collector)
      safe('beast before',function() if identity and not suspended then Beasts.before(beasts,ctx:get(),collector:get(),Game,clock()) end end)
    end,function(ctx,collector)
      safe('beast after',function() beast_event(Beasts.after(beasts,ctx:get(),collector:get(),Game,clock())) end)
    end)
  end
  if C.observe_crafting then
    hook('/Script/Phoenix.BrewingSite:CollectPotion',function(ctx,collector)
      safe('potion before',function()
        if identity and not suspended then Activities.potion_before(work,ctx:get(),collector:get(),Game) end
      end)
    end,function(ctx,collector,success,left)
      safe('potion after',function()
        activity(Activities.potion_after(work,ctx:get(),collector:get(),success:get(),left:get(),Game))
      end)
    end)
    hook('/Script/Phoenix.HerbPlot:HarvestHerb',function(ctx,collector)
      safe('herb before',function()
        if identity and not suspended then Activities.herb_before(work,ctx:get(),collector:get(),Game) end
      end)
    end,function(ctx,collector)
      safe('herb after',function()
        activity(Activities.herb_after(work,ctx:get(),collector:get(),Game))
      end)
    end)
  end
  if C.observe_trade then
    hook('/Script/Phoenix.InventoryManagerInterface:SellItemFromPlayerInventoryBP',function(ctx,item,count,vendor)
      local v=safe('sale pre read',function()
        if identity and not suspended and not restart_pending then return {view=Game.sale_view(item:get()),quantity=count:get(),reason=Game.item_id(vendor:get()),clock=clock()} end
      end)
      Economy.before(economy,'sale',v and v.view,v and v.clock,v and v.quantity,v and v.reason)
    end,function(ctx,item,count,vendor,earned)
      local v=safe('sale post read',function()
        if identity and not suspended and not restart_pending then return {view=Game.sale_view(item:get()),quantity=count:get(),reason=Game.item_id(vendor:get()),earned=earned:get(),clock=clock()} end
      end)
      local e=Economy.after(economy,'sale',v and v.view,v and v.clock,v and v.quantity,v and v.reason,v and v.earned)
      if e then activity(e) end
    end)
  end
  if C.observe_inventory then
    local function read(character,item,delta,reason,holder,variation,unique,stolen)
      if not identity or suspended or restart_pending then return nil end
      local r=reason:get(); local n=delta:get()
      if type(n)~='number' or n==0 or unique:get()~=false or stolen:get()~=false then return nil end
      local view=Game.inventory_view(character:get(),item:get(),holder:get(),variation:get(),false)
      local match=Game.currency_matches(C,item:get(),holder:get(),variation:get())
      local kind
      if n<0 and r==22 then kind=match and 'expense' or (C.diagnostics and 'debit_probe' or nil)
      elseif n<0 and r==20 and not match and Game.food_matches(C,item:get(),holder:get(),variation:get()) then kind='food_used'
      elseif n>0 and not match then kind=r==22 and 'purchase' or r==21 and 'forage' or nil end
      return {kind=kind or 'ignored',view=view,quantity=math.abs(n),clock=clock()}
    end
    hook('/Script/Phoenix.InventoryManagerInterface:AdjustCount',
      function(ctx,character,item,delta,reason,holder,variation,suppress,special,other,unique,stolen,keep)
        local v=safe('inventory pre read',function() return read(character,item,delta,reason,holder,variation,unique,stolen) end)
        Economy.before(economy,v and v.kind or 'ignored',v and v.view,v and v.clock,v and v.quantity,v and v.kind)
      end,
      function(ctx,character,item,delta,reason,holder,variation,suppress,special,other,unique,stolen,keep)
        local v=safe('inventory post read',function() return read(character,item,delta,reason,holder,variation,unique,stolen) end)
        local e=Economy.after(economy,v and v.kind or 'ignored',v and v.view,v and v.clock,v and v.quantity,v and v.kind)
        if e and e.kind=='debit_probe' then
          log('Purchase debit candidate: item='..e.reason..' holder='..tostring(e.holder)..' variation='..tostring(e.variation)..' delta='..e.amount)
        elseif e then activity(e) end
      end)
  end
  if C.observe_spell_start or C.observe_revelio or C.experimental_revelio_range then
    hook('/Script/Phoenix.SpellTool:Start',function(ctx)
      safe('spell start',function()
        local obj=ctx:get()
        if identity and not suspended and not restart_pending and (C.observe_revelio or C.experimental_revelio_range) then
          local v=Game.revelio_view(obj,clock())
          if v then Utility.begin(utility,s,v,C.experimental_revelio_range,Game.revelio_scale) end
        end
        if C.observe_spell_start then spell_event('practice',obj) end
      end)
    end,function(ctx)
      safe('revelio pulse start',function()
        if not utility.pulse then return end
        local v=Game.revelio_view(ctx:get(),clock())
        if not v then return end
        local e=Utility.pulse(utility,s,v,false); if C.observe_revelio and e then commit(e) end
      end)
    end)
  end
  if C.observe_revelio or C.experimental_revelio_range then
    hook('/Script/Phoenix.RevelioSpellTool:BeginRevealFade',function(ctx)
      safe('revelio fade',function()
        if not utility.pulse and not utility.owned then return end
        local v=Game.revelio_view(ctx:get(),clock()); if not v then return end
        local e=Utility.pulse(utility,s,v,true); if C.observe_revelio and e then commit(e) end
        if utility.owned then Utility.release(utility,v,Game.revelio_scale) end
      end)
    end)
  end
  if C.observe_spell_effect then
    hook('/Script/Phoenix.SpellTool:OnAffectTarget',function(ctx,target,component,affected)
      safe('spell effect',function()
        if affected:get()==true and valid(target:get()) then spell_event('spell',ctx:get(),target:get()) end
      end)
    end)
  end
  if C.observe_interactions then
    hook('/Script/Phoenix.Biped_Player:InteractingWithActor',function(ctx,target)
      safe('npc interaction',function()
        if not Game.same_player(ctx:get()) then return end
        local id=Game.npc_id(target:get()); local c=clock()
        if id and c and identity and not suspended then
          Life.interaction(life,id,c)
          commit{id='interaction:'..c.day..':'..id,kind='interaction',day=c.day,minute=c.minute,npc=id}
        end
      end)
    end)
  end
  if C.observe_dialogue_choices or next(C.native_dialogue_actions or {}) then
    hook('/Script/Phoenix.AnalyticsManager:HandleNPCAction',function(ctx,npc,action,detail,conversation,dialogue,choice,total)
      safe('npc dialogue choice',function()
        if not identity or suspended or restart_pending then return end
        local c=clock(); local current=Game.identity()
        if not c or not current or current.name~=identity.name or current.house~=identity.house then return end
        local raw={npc=Game.item_id(npc:get()),conversation=Game.item_id(conversation:get()),action=Game.text(action:get()),choice=choice:get(),total=total:get()}
        if next(C.native_dialogue_actions or {}) and NativeFlow.capture(native_flow,c,Game.current_dialogue(),identity,raw,C,os.time()) then return end
        if not C.observe_dialogue_choices then return end
        local e=Life.choice(life,c,raw.npc,raw.conversation,raw.choice,raw.total)
        if e and commit(e) then
          local consequence=Bonds.event(C,s,e); if consequence then commit(consequence) end
          if C.npc_life then for _,m in ipairs(NPC.completions(s,c)) do commit(m) end end
        end
      end)
    end)
  end
  if C.observe_meals then
    for _,size in ipairs({'Small','Large'}) do
      local name='ABL_EatFood'..size
      local kind=size:lower()
      local base='/Game/Pawn/Student/Abilities/Interactions/PartialBody/'..name..'.'..name..'_C:'
      hook(base..'OnAbilityInterrupt',function(ctx,context)
        safe('meal interruption',function() Meals.interrupt(meals,kind,Game.meal_context(ctx:get(),context:get())) end)
      end)
      hook(base..'OnAbilityEnd',function(ctx,context)
        safe('meal end',function()
          if not registered[base..'OnAbilityInterrupt'] or not identity or suspended then return end
          local c=clock()
          local e=Meals.finish(meals,kind,Game.meal_context(ctx:get(),context:get()),c,os.time())
          if e then e.activity=Meals.period(c); e.id='meal:'..c.day..':'..(store.count+1); commit(e) end
        end)
      end)
      hook(base..'OnAbilityStart',function(ctx,context)
        safe('meal start',function()
          if registered[base..'OnAbilityInterrupt'] and registered[base..'OnAbilityEnd'] and identity and not suspended then
            Meals.start(meals,kind,Game.meal_context(ctx:get(),context:get()),clock(),os.time())
          end
        end)
      end)
    end
  end
end
if C.experimental_meal_actions and C.observe_meals then
  key('F2',function()
    local c=clock(); local current=Game.identity()
    if not c or not identity or not current or suspended or restart_pending or current.name~=identity.name or current.house~=identity.house then return end
    local selected=Game.food_station(C)
    if not selected then notify('Подойди к доступному столу Большого зала и остановись'); return end
    local name='ABL_EatFood'..(selected.kind=='large' and 'Large' or 'Small')
    local base='/Game/Pawn/Student/Abilities/Interactions/PartialBody/'..name..'.'..name..'_C:'
    if not registered[base..'OnAbilityStart'] or not registered[base..'OnAbilityEnd'] or not registered[base..'OnAbilityInterrupt'] then
      notify('Игровая способность еды ещё не доступна'); return
    end
    if Game.start_meal(C,selected) then log('Native meal ability activation requested; waiting for completion observer')
    else notify('Сейчас игровая анимация еды недоступна') end
  end,true)
end
if telemetry then
  local telemetry_pending=false
  local telemetry_errors=0
  LoopAsync(150,function()
    if not telemetry_pending then
      telemetry_pending=true
      local ok=pcall(ExecuteInGameThread,function()
        telemetry_pending=false
        local sample=nil
        if identity and not suspended and not restart_pending then sample=Game.flight_telemetry() end
        local written=Telemetry.write(telemetry,sample)
        if written then telemetry_errors=0
        else
          telemetry_errors=telemetry_errors+1
          if telemetry_errors==1 then log('Flight telemetry write failed; bridge will neutralize') end
        end
      end)
      if not ok then telemetry_pending=false end
    end
    return false
  end)
  log('Local flight telemetry enabled: '..telemetry.path)
end
local ticks=0
LoopAsync(math.max(1000,C.interval_ms),function()
  in_thread(function()
    ticks=ticks+1
    if ticks%15==1 then safe('lifecycle',lifecycle); safe('probes',probes) end
    tick()
  end)
  return false
end)
log('0.3.0 loaded; natural gameplay enabled, developer shortcuts '..(C.developer_shortcuts and 'enabled' or 'disabled')..'. Native mutations opt-in.')
