extends Node
var arena
var failures = 0

func check(condition: bool, title: String) -> void:
	if condition: print("PASS: "+title)
	else: failures += 1; push_error("FAIL: "+title)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate(); add_child(arena)
	arena.set_physics_process(false)
	await get_tree().physics_frame
	check(arena.MAX_PLAYERS==4,"native 3D room admits four players")
	var points: Array = []
	for index in 4:
		check(not points.has(arena.spawn_point(index)),"distinct party spawn "+str(index)); points.append(arena.spawn_point(index))
	check(arena.hud.cast_bar.get_parent()==arena.hud.bottom,"cast bar is above the skill bar")
	check(arena.hud.quality_picker.get_parent()==arena.hud.adventure.settings.get_child(0),"graphics controls belong to the settings panel")
	check(not arena.hud.adventure.settings.visible,"settings start closed")
	var library = preload("res://Scripts/3D/BuildLibrary3D.gd").new()
	library.path = "user://test_adventure_builds.json"
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(library.path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(library.path+suffix))
	var build = {"spec":"destruction","choices":[0,0,0]}
	check(library.save_build("Aurora","Vazio",build)==OK,"named build is saved atomically")
	check(library.save_build("Aurora","Vazio II",build,0)==OK,"explicit save can replace a selected slot")
	var loaded = preload("res://Scripts/3D/BuildLibrary3D.gd").new(); loaded.path = library.path; loaded.load_library()
	check(loaded.slots.Aurora[0].name=="Vazio II" and TalentTree3D.valid("Aurora",loaded.slots.Aurora[0].build),"reload restores a usable build and converts JSON choices")
	check(loaded.save_build("Aurora","Fraude",{"spec":"holy","choices":[0,0,0]})!=OK,"foreign specialization is never persisted")
	var file = FileAccess.open(library.path,FileAccess.WRITE); file.store_string("{broken"); file.close(); loaded.load_library()
	check(loaded.recovered and loaded.slots.Aurora[0].name=="Vazio","a truncated primary recovers the previous backup")
	file = FileAccess.open(library.path,FileAccess.WRITE); file.store_string('{"version":99,"slots":{}}'); file.close(); loaded.load_library()
	check(loaded.read_only and loaded.save_build("Aurora","Antiga",build)!=OK,"future library formats are preserved instead of overwritten")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(library.path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(library.path+suffix))
	arena.select_hero("Aurora"); arena.select_build(build); arena.start_solo()
	var actor = arena.actors[1]; actor.position = Vector3.ZERO
	arena.actors[-1].position = Vector3(0,0,-1)
	check(arena.accept_command(1,"dest_bolt",-1,arena.round_id).is_empty(),"a real specialization cast begins through the server command path")
	actor.kit.cast_remaining = .12
	var resource: int = actor.fury
	check(arena.command_queue.offer(actor,"dest_veil",1,Vector3(INF,INF,INF),arena.round_id),"a press near cast completion is buffered")
	check(actor.fury==resource and not actor.cooldowns.has("dest_veil"),"buffering never prepays a cost or starts a cooldown")
	actor.server_tick(.13); arena.command_queue.tick(arena,.13)
	check(actor.cooldowns.has("dest_veil") and actor.fury<resource,"buffer consumes once after the current cast completes")
	check(arena.command_queue.entries.is_empty(),"successful intent cannot replay")
	check(not arena.command_queue.offer(actor,"holy_mend",1,Vector3.ZERO,arena.round_id),"foreign abilities cannot enter the queue")
	actor.cooldowns.clear(); actor.kit.buffs.clear(); actor.fury=100; actor.cast("dest_bolt",-1); actor.kit.cast_remaining=.12
	arena.command_queue.offer(actor,"dest_veil",1,Vector3(INF,INF,INF),arena.round_id)
	actor.move_input=Vector2.RIGHT; actor.server_tick(.02)
	check(arena.command_queue.entries.is_empty(),"movement cancellation also discards a queued follow-up")
	actor.move_input=Vector2.ZERO
	check(not arena.director.select_mode("practice"),"mode changes are blocked during active combat")
	arena.finish_round("defeat")
	check(arena.director.select_mode("expedition"),"host can select an expedition between fights")
	arena.start_round()
	check(arena.selected_arena=="ruins" and arena.director.step==0,"expedition begins in the ruins")
	check(not arena.director.choose_blessing(1,"echo",arena.round_id),"rewards cannot be chosen before victory")
	arena.finish_round("victory")
	check(not arena.director.can_continue(),"continuation waits for the party's reward")
	check(not arena.director.choose_blessing(999,"echo",arena.round_id),"nonmembers cannot choose expedition rewards")
	check(arena.director.choose_blessing(1,"echo",arena.round_id),"victory grants one approved modifier")
	check(not arena.director.choose_blessing(1,"volatile",arena.round_id),"a player cannot choose twice")
	arena.start_round()
	check(arena.selected_arena=="forge" and arena.director.step==1,"continuation advances to the forge")
	var boss = arena.actors[-1]
	check(boss.enemy_kind=="colossus" and boss.model_key()=="ForgeColossus","forge uses its original armored boss model")
	check(boss.animation_player.has_animation("prepare_hammer") and boss.animation_player.has_animation("overheat"),"forgemaster has authored preparation and release clips")
	actor = arena.actors[1]; actor.position = ArenaCatalog3D.definition("forge").objects[0].point
	check(arena.rules.interact(1).contains("ativado"),"forge valve remains usable")
	check(arena.rules.filter_damage(boss,100)==135,"opening a valve exposes the furnace core")
	boss.position = Vector3.ZERO; actor.position = Vector3(0,0,2)
	arena.encounter.begin_cast("hammer",boss,actor); actor.position.x = 2.05
	var hp: int = actor.hp; arena.encounter.resolve(boss)
	check(actor.hp==hp,"moving outside the hammer boundary avoids damage")
	actor.position = Vector3(0,0,2); arena.encounter.begin_cast("hammer",boss,actor); arena.encounter.resolve(boss)
	check(actor.hp<hp,"standing inside the hammer boundary takes damage")
	boss.hp = roundi(boss.max_hp*.3); arena.encounter.server_tick(.01)
	check(arena.encounter.boss_phase==3,"boss transitions to its final phase at low health")
	check(arena.actors.has(-303),"the final forge phase introduces a supporting construct")
	arena.finish_round("victory"); arena.director.choose_blessing(1,"volatile",arena.round_id); arena.start_round()
	check(arena.director.is_event() and arena.rules.stage=="event" and arena.actors[-1].dormant,"garden is a cooperative purification event")
	actor = arena.actors[1]; actor.position = Vector3.ZERO; hp = actor.hp
	var hazard = arena.rules.add_hazard("thorns",Vector3.ZERO,2,0,1,6)
	arena.rules.apply_hazard(hazard)
	check(actor.hp<hp,"environment damage still works while the event boss is hidden")
	for index in 2:
		actor.position = ArenaCatalog3D.definition("garden").objects[index].point; arena.rules.interact(1)
	check(arena.phase=="victory" and arena.director.event_flowers.size()==2,"purifying both flowers completes the garden event")
	arena.director.choose_blessing(1,"plague",arena.round_id); arena.start_round(); boss = arena.actors[-1]; actor = arena.actors[1]
	check(arena.selected_arena=="dock" and boss.enemy_kind=="admiral","final encounter uses the Storm Admiral")
	check(boss.animation_player.has_animation("prepare_tide") and boss.animation_player.has_animation("storm_mark"),"admiral has distinct naval spell clips")
	boss.position = Vector3.ZERO; actor.position = Vector3(0,0,1); hp = actor.hp
	arena.encounter.begin_cast("tide",boss,actor); arena.encounter.resolve(boss)
	check(actor.hp==hp,"the tide's central safe area matches its telegraph")
	actor.position = Vector3(0,0,3); arena.encounter.begin_cast("tide",boss,actor); arena.encounter.resolve(boss)
	check(actor.hp<hp,"the tide damages the outer ring")
	var victim = arena.spawn_actor(-401,true,Vector3(1,0,1),"SirGura","gladiator"); victim.max_hp=10; victim.reset_combat()
	actor.kit.dots.append({"id":"aff_corruption","target":-401,"power":2,"time":6.0,"tick":.5})
	arena.hit(actor,victim,50)
	check(actor.kit.dots.any(func(dot): return dot.target==-1 and dot.id=="aff_corruption" and dot.time==6.0),"contagious modifier transfers remaining own DoT time to a nearby survivor")
	arena.finish_round("victory")
	check(arena.director.completed and not arena.director.metrics.report.is_empty(),"final victory completes the expedition and records its report")
	var copy = preload("res://Scripts/3D/RunDirector3D.gd").new(arena); copy.unpack(arena.director.pack())
	check(copy.completed and copy.step==3 and copy.blessings[1].size()==3,"late-join state includes route, completion and all modifiers")
	arena.director.select_mode("practice"); arena.start_round(); actor = arena.actors[1]
	check(arena.actors[-1].enemy_kind=="dummy" and arena.actors[-1].max_hp==1000000,"practice supplies a durable idle target")
	actor.fury=0; actor.cooldowns.dest_bolt=10
	check(arena.director.refill_practice(1) and actor.fury==100 and actor.cooldowns.is_empty(),"training controls restore resources and cooldowns")
	check(not arena.director.refill_practice(999),"practice controls reject unknown players")
	var ally = arena.spawn_actor(2,false,actor.position+Vector3(.5,0,0),"SirGura")
	ally.receive_damage(9999)
	check(arena.director.support.begin_rescue(1),"a living ally can start a nearby rescue")
	arena.director.support.tick(3.1)
	check(ally.alive() and ally.hp==roundi(ally.max_hp*.35),"three uninterrupted seconds revive at 35 percent health")
	ally.receive_damage(9999)
	check(not arena.director.support.begin_rescue(1),"each fallen player has only one rescue per round")
	check(arena.director.support.ping(1,Vector3.ZERO,arena.round_id),"a member can place a ground marker")
	check(not arena.director.support.ping(1,Vector3.ONE,arena.round_id),"marker requests are rate limited")
	check(not arena.director.support.ping(2,Vector3.INF,arena.round_id),"nonfinite marker positions are rejected")
	check(not arena.director.support.ping(999,Vector3.ZERO,arena.round_id),"outsiders cannot place markers")
	arena.director.support.tick(4.1)
	check(arena.director.support.pings.is_empty(),"ground markers expire predictably")
	var before: int = arena.actors[-1].hp
	arena.director.metrics.skill_context[1]="dest_bolt"; arena.hit(actor,arena.actors[-1],10); arena.director.metrics.skill_context.erase(1)
	check(arena.director.metrics.players[1].skills.dest_bolt==before-arena.actors[-1].hp,"per-skill report counts effective health damage")
	arena.director.metrics.tick(arena,2); arena.finish_round("victory")
	check(arena.director.metrics.report.duration>=2,"report excludes the lobby and measures active combat")
	check(arena.command_queue.entries.is_empty(),"round end clears all buffered intents")
	for map_id in ArenaCatalog3D.IDS:
		arena.select_arena(map_id); arena.start_round()
		var training_hp: int = arena.actors[1].hp
		arena._physics_process(10.0)
		check(arena.actors[-1].enemy_kind=="dummy" and arena.actors[-1].alive() and not arena.actors[-1].dormant,"practice always has an active dummy on "+map_id)
		check(arena.actors[1].hp==training_hp and arena.rules.hazards.is_empty() and not arena.actors.values().any(func(unit): return unit.actor_id<=-100),"practice suppresses hazards and waves on "+map_id)
		arena.finish_round("defeat")
	arena.director.select_mode("encounter"); arena.select_arena("coliseum")
	arena.spawn_actor(3,false,arena.spawn_point(2),"Lulu"); arena.spawn_actor(4,false,arena.spawn_point(3),"Teo")
	arena.start_round()
	var wave = arena.actors.values().filter(func(unit): return unit.actor_id<=-100)
	check(wave.size()==4,"four-player Coliseum opens with four gladiators")
	check(wave.all(func(unit): return unit.max_hp==96),"four-player wave health scales independently of enemy count")
	for unit in wave: unit.hp=0
	arena.rules.tick_waves(2.1)
	check(arena.rules.wave_index==2 and arena.actors.values().filter(func(unit): return unit.actor_id<=-100).size()==5,"second four-player wave safely uses all five spawn positions")
	arena.disconnect_game()
	check(arena.director.blessings.is_empty() and not arena.director.started,"leaving clears session modifiers and route state")
	print("Adventure 3D failures: "+str(failures)); get_tree().quit(1 if failures else 0)
