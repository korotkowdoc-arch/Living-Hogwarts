return {
  house='gryffindor', -- only used for domain model; does not change the in-game house
  notifications=true,
  diagnostics=true,
  developer_shortcuts=false, -- all F-key/gamepad chord tools are development-only
  natural_progress=true, -- ordinary confirmed gameplay starts matching career work
  native_creator_content=true, -- actual custom LH_* missions/stats must exist; absent content is inert
  native_quest_requests={}, -- extra author-owned commands, no arbitrary native stat writes
  native_conversation_entries={}, -- dedicated NPC -> exact loaded asset/path/id with authored DB registration; empty denies all
  experimental_native_conversation_entries=false,
  native_quest_conditions={}, -- authored=true, mission='lh_...', step=exact condition, kind=verified outcome, optional subject/npc/reason/activity/spell/amount
  experimental_native_quest_conditions=false,
  native_broom_courses={}, -- course ID -> {anchors={exact real start,point1,point2,point3}}
  native_dialogue_actions={}, -- exact NPC -> conversation ID -> {asset=full loaded asset name,action=exact native analytics action,total=N,choices={[index]={kind='meeting_plan',activity='study'}}}; authored content only
  interval_ms=2000,
  -- Passive observers do not modify native game state. Active experiments require explicit opt-in.
  observe_spell_start=true,
  observe_spell_effect=true,
  experimental_magic_mastery=false, -- native combat-only cooldown coefficient, max +15%; separate test save
  experimental_individual_cooldowns=false, -- mutually exclusive with global mastery modifier
  individual_cooldowns={}, -- spell ID -> {raw=exact SpellType, cooldown_name=verified FName, seconds_per_rank=signed adjustment, improvement='increase'|'decrease'}
  observe_revelio=true, -- actual native reveal radius, not cast attempt
  observe_disillusionment=true, -- continuous real non-cloak stealth movement
  experimental_revelio_range=false, -- opt-in owned BaseRangeScale per pulse; +10/20/30% by rank, game verification needed
  observe_lumos=true, -- actual player-owned active Lumos, no hit needed
  experimental_lumos_radius=false, -- local radius +10/20/30% by utility mastery, separate test save
  lumos_manual_mode=false, -- developer-only manual comparison; normal gameplay uses ordinary Lumos
  repair_jobs=true, -- ordinary confirmed Reparo, up to three daily jobs
  care_jobs=true, -- normal feeding/brush starts target-specific sanctuary care
  experimental_repair_job_navigation=false, -- optional native waypoint, never replace current route
  observe_repairs=true, -- read-only real object state transitions
  observe_interactions=true,
  practical_assignments=true,
  observe_teachers=true, -- actual teacher at configured native station; empty mapping disables observations
  teachers={}, -- subject -> {npc=exact ID,station=exact StationComponent full name, dialogue={path=...,id=...}}
  experimental_teacher_dialogue=false, -- F11 in classroom, only loaded authored conversation assets
  school_assessments=true, -- actual classroom results + observed attendance; mod-only grades
  observe_crafting=true,
  observe_trade=true,
  observe_inventory=true, -- actual count deltas; purchases/foraging, never changes inventory
  daily_contracts=true,
  weekly_projects=true, -- seven-day goals across actual school, trade, travel and social events
  academic_programme=true,
  npc_life=true,
  observe_npc_routines=true, -- nearby known NPC station history, read-only, session-only
  experimental_npc_activities=false, -- native finite station task, explicit author-approved non-story students only
  npc_activity_students={}, -- exact IDs -> true; empty denies all
  experimental_npc_auto_leisure=false, -- discover actual lounge chairs, still requires explicit permitted student IDs
  npc_auto_station_actions={relax=146}, -- optional verified study/meal social action IDs enable automatic paired stations
  npc_leisure_windows={{720,840},{1080,1320}}, -- optional third value: 'study'/'meal'/'relax'; defaults to relax
  npc_leisure_duration=20, npc_leisure_speed=0, -- historical API args; verify duration and speed semantics in-game
  npc_daily_activities={} , -- ordered entries: id,npc,activity,start,finish,station,action,connection,duration,speed; optional player_station component
  persistent_npc_routines=true, -- max eight observations/day in profile; infer meeting window after three distinct days
  experimental_npc_navigation=false, -- F8: explicit waypoint to actual available NPC; never override active route
  observe_world_events=true,
  experimental_world_event_routes=false, -- F9: only observed native load callbacks and live matching event actors
  observe_stations=true, -- actual native station membership, optional compatibility with furniture mods
  experimental_npc_greetings=false, -- F6: native greeting requests, opt-in
  experimental_meeting_greetings=false, -- automatic native greeting request only for a nearby planned, allowed NPC
  greeting_npcs={}, -- exact lower-case character IDs -> true
  currency=nil, -- exact {item=...,holder=...,variation=...} verified on installed game
  experimental_native_wages=false, -- Ctrl+F12, requires persistent profile and verified currency/reason
  wage_reward_reason=nil, -- exact native EInventoryChangeReason for rewards; never guess
  experimental_furniture=false, -- developer-only direct dispatch, separate test save
  experimental_native_station_prompts=false, -- allow native interaction on exact tested station, no custom menu
  native_station_prompts={}, -- exact station -> {permission=verified old PIP,callout=verified GetInteractionText(),action=verified SocialAction ID}; must match native available option
  experimental_auto_furniture=false, -- discover own bed / native chair predicates; explicit overrides take precedence
  furniture_actions={}, -- full Station name -> {kind='seat',action=146}; own bed: kind='bed',action=143; verified study/meal actions
  player_station_actions={}, -- optional verified study/meal IDs for automatic native station selection
  experimental_home_wait=false, -- F2 at own bed, native time wait only; separate test save
  experimental_dialogue_assets=false, -- Ctrl+F6; explicit loaded Creator Kit conversation asset
  dialogue_effects={}, -- exact NPC -> authored conversation ID -> {total=...,choices={[index]='kindness'|'insult'|'apology'|'interest'|'withdraw'}}
  dialogue_assets={}, -- NPC id -> single asset or ordered variants with min_trust, meeting_activity, graduate, priority
  observe_astronomy=true,
  native_guide=true,
  gamepad_guide={enabled=false,keys={'Gamepad_LeftThumbstick','Gamepad_RightThumbstick'},hold=1.0}, -- opt-in; native actions are not suppressed -- native Phoenix popup, log/HUD fallback
  npc_labels={}, -- optional verified NPC ID -> localized display name
  experimental_meal_actions=false, -- opt-in native animation activation on a separate test save
  food_station_types={[23]='large',[24]='large',[25]='large'}, -- historical SDK: Great Hall tables
  food_stations={}, -- optional exact station full name -> small/large; no generic table assumption
  food_items={}, -- verified item ID -> {holder=...,variation=...}, no guessed food
  preferred_food=nil, -- exact configured item ID for F1
  experimental_food_use=false,
  observe_meals=true, -- count only complete player-owned animation with all three callbacks
  shared_practice=true,
  observe_beasts=true,
  experimental_conversation_actions=false, -- opt-in native interaction, does not create dialogue assets
  conversation_npcs={}, -- exact verified NPC IDs; empty denies all
  experimental_companion_actions=false, -- opt-in native game state changes; separate test save only
  experimental_meeting_companions=false, -- auto request native follow for an explicit nearby plan; separate test save
  meeting_companion_npcs={}, -- exact permitted NPC IDs; empty denies all
  field_trips=true,
  broom_field_trips=true, -- solo field travel by real broom; land and stay at destination to finish
  mount_field_trips=true, -- confirmed active creature mount; dismount at target
  observe_mount_journeys=true, -- separate real ground/air transport, no native writes
  school_expeditions=true, -- up to three distinct live destinations per day; no fast travel credit
  auto_expedition_legs=true, -- continue after actual arrival; same participants, no automatic waypoint
  experimental_field_navigation=false, -- explicit key only; never replace existing path
  observe_journeys=true, -- read-only journeys between actual loaded landmarks, no teleport credit
  observe_flight=true,
  dual_sense_telemetry=false, -- opt-in local file bridge; no output to controller from Lua
  flight_telemetry_path=nil, -- default %TEMP%/LivingHogwarts.flight.tsv
  observe_bed_sleep=true, -- actual own bed and uninterrupted asleep state, including midnight
  experimental_sleep_recovery=false, -- once per newly committed bed_sleep in attached profile, up to 10% max health
  experimental_morning_wake=false, -- native exit only for bed interaction owned by this mod
  broom_courses=true, -- F4 on a controlled broom: optional timed route over three real landmarks
  observe_life=true, -- actual companion movement and asleep state, never forces AI or time
  observe_dialogue_choices=true, -- experimental native analytics observer
  -- Deliberate opt-in: one profile file per character/branch of saves.
  -- Leave nil for session-only mode; F11 explicitly binds after loading.
  profile_path=nil,
  native_checkpoint_dir=nil, -- provisioned by installer when one save directory is found
  native_save_files={}, -- exact discovered save filename/slot mappings; no guessed slots
  school={min_minutes=10,zones={},auto_regions=true,region_labels={},anchor_labels={},experimental_navigation=false}, -- exact rooms/anchors; no invented XYZ
  npc_classes={}, -- exact author-verified class -> stable NPC id
  spell_classes={}, -- exact author-verified class -> {spell=...,subject=...}
  exploration=true,
  diagnostic_classes={'Scheduler','PhoenixHUD','Biped_Player','UIManager','FastTravelLocation','CreatureManager','Station','ConversationComponent','CompanionManager'}
}
