extends Node

var failures = 0
var arena: Node3D

func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	# Exercise the shared dual-hit primitives using the retained internal fixture.
	arena.selected_hero="Tiagolas"
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	await get_tree().physics_frame
	var hero: Tiagolas3D = arena.actors[1]
	var boss: Tiagolas3D = arena.actors[-1]
	var skeletons = hero.visual.find_children("*", "Skeleton3D", true, false)
	check(skeletons.size() == 1 and skeletons[0].get_bone_count() >= 16, "authored humanoid skeleton imported")
	check(hero.animation_player.get_animation_list().size() >= 9 and hero.animation_tree.active, "nine skeletal clips driven by AnimationTree")
	for clip in ["idle", "run", "dual_attack", "cross", "dash", "guard", "spin", "hit", "death"]:
		var animation = hero.animation_player.get_animation(clip)
		var skeletal = false
		for track in animation.get_track_count():
			if String(animation.track_get_path(track)).contains("Skeleton3D:"):
				skeletal = true
		check(animation.length > 0 and skeletal, "bone animation tracks: " + clip)
	var bone = skeletons[0].find_bone("mixamorig_LeftArm")
	if bone < 0:
		bone = skeletons[0].find_bone("mixamorig:LeftArm")
	if bone < 0:
		bone = skeletons[0].find_bone("LeftArm")
	check(bone >= 0, "arm bone is addressable")
	if bone >= 0:
		hero.playback.start("dual_attack", true)
		hero.animation_tree.advance(0.2)
		var first = skeletons[0].get_bone_pose_rotation(bone)
		hero.animation_tree.advance(0.2)
		var second = skeletons[0].get_bone_pose_rotation(bone)
		check(not first.is_equal_approx(second), "attack changes arm pose rather than moving a static model")
	reset_pair(hero, boss)
	check(hero.basic_attack(), "melee dual basic attack accepted")
	hero.server_tick(0.13)
	check(boss.hp == 595 and hero.fury == 5 and hero.cadence == 0, "main-hand contact generates five Fury")
	hero.server_tick(0.18)
	check(boss.hp == 590 and hero.fury == 10 and hero.cadence == 1, "off-hand follows 180 ms later and builds Cadence")
	check(not hero.basic_attack(), "basic attack cannot bypass one-second interval")
	hero.server_tick(0.7)
	check(boss.hp == 590, "expired pending hits do not repeat")
	hero.cadence = 3
	hero.cadence_time = 4
	check(hero.cast("twin_cross", -1).is_empty(), "Corte Cruzado accepted in range")
	check(boss.hp == 560 and hero.cadence == 0 and hero.fury == 20, "Corte consumes three stacks for thirty damage and ten Fury")
	check(not hero.cast("twin_cross", -1).is_empty() and boss.hp == 560, "Corte cooldown is authoritative")
	hero.cooldowns.clear()
	hero.position = Vector3(0, 0, 6)
	check(not hero.cast("twin_cross", -1).is_empty() and not hero.cooldowns.has("twin_cross"), "out-of-range cast does not consume cooldown")
	check(not hero.cast("blade_guard", 1).is_empty() and hero.fury == 20, "insufficient Fury cannot purchase guard")
	check(not hero.cast("twin_cross", 1).is_empty(), "friendly target rejected")
	reset_pair(hero, boss)
	hero.cadence = 3
	hero.cadence_time = 0.2
	hero.server_tick(0.3)
	check(hero.cadence == 0, "Cadence expires after its time window")
	hero.basic_attack()
	hero.position = Vector3(0, 0, 5)
	hero.server_tick(0.4)
	check(boss.hp == 600 and hero.fury == 0, "delayed hits revalidate distance and grant no Fury on a miss")
	reset_pair(hero, boss)
	hero.basic_attack()
	hero.receive_damage(999)
	hero.server_tick(1)
	check(boss.hp == 600 and hero.pending.is_empty(), "death cancels both pending sword hits")
	reset_pair(hero, boss)
	hero.fury = 100
	check(hero.cast("blade_guard", 1).is_empty() and hero.fury == 70 and hero.shield == 24, "guard costs thirty Fury and grants twenty-four shield")
	hero.receive_damage(8)
	check(hero.hp == 140 and hero.shield == 16 and hero.fury == 82 and boss.hp == 592, "first actual guard absorption generates Fury and one riposte")
	hero.receive_damage(8)
	check(hero.shield == 8 and hero.fury == 82 and boss.hp == 592, "subsequent guard absorption cannot duplicate riposte")
	hero.server_tick(3.1)
	check(hero.shield == 0 and not hero.riposte, "guard expires after three seconds")
	reset_pair(hero, boss)
	hero.fury = 65
	check(hero.cast("blade_dance", 1).is_empty() and hero.fury == 0, "Dança costs sixty-five Fury")
	for index in 8:
		hero.server_tick(0.5)
	check(boss.hp == 552 and hero.dance_time == 0, "Dança deals exactly eight six-damage pulses")
	hero.server_tick(1)
	check(boss.hp == 552, "Dança never produces a ninth pulse")
	reset_pair(hero, boss)
	hero.fury = 65
	hero.cast("blade_dance", 1)
	hero.server_tick(0.5)
	hero.position = Vector3(0, 0, 5)
	hero.server_tick(3.5)
	check(boss.hp == 594, "Dança radius follows the moving caster")
	reset_pair(hero, boss)
	hero.fury = 65
	hero.cast("blade_dance", 1)
	hero.receive_damage(999)
	hero.server_tick(4)
	check(boss.hp == 600 and hero.dance_time == 0, "caster death cancels every remaining spin pulse")
	reset_pair(hero, boss)
	hero.position = Vector3(0, 0, 2.1)
	check(hero.cast("steel_step", -1).is_empty(), "Passo accepted within 3.6 meters")
	for index in 50:
		hero.server_tick(1.0 / 60)
	check(boss.hp == 590 and hero.fury == 10 and hero.position.distance_to(boss.position) <= 1.1, "dash approaches enemy once, hits once and generates Fury")
	reset_pair(hero, boss)
	hero.position = Vector3(-5.4, 0, -0.3)
	boss.position = Vector3(-2.3, 0, -0.3)
	hero.cast("steel_step", -1)
	for index in 55:
		hero.server_tick(1.0 / 60)
	check(boss.hp == 600 and hero.fury == 0 and hero.position.x < -4.5, "dash respects pillar collision and cannot hit through cover")
	reset_pair(hero, boss)
	hero.position = Vector3(0, 0, 4)
	hero.move_input = Vector2(1, 0)
	for index in 60:
		hero.server_tick(1.0 / 60)
	check(absf(hero.position.x - 3) < 0.08 and absf(hero.position.y) < 0.01, "server movement is three meters per second on XZ")
	hero.position = Vector3(10.4, 0, 4)
	for index in 60:
		hero.server_tick(1.0 / 60)
	check(hero.position.x <= 10.5, "movement stays within arena bounds")
	check(not arena.accept_input(999, Vector2.ONE, -1, true, arena.round_id), "unregistered sender cannot control an actor")
	check(not arena.accept_input(1, Vector2(NAN, 0), -1, true, arena.round_id), "nonfinite network input rejected")
	check(not arena.accept_input(1, Vector2.ONE, -1, true, arena.round_id - 1), "stale-round input rejected")
	check(arena.accept_input(1, Vector2(999, 999), 1, true, arena.round_id) and hero.move_input.length() <= 1.001 and hero.target_id == 1, "network input speed clamped and friendly target available for healing")
	check(not arena.accept_command(999, "blade_guard", 1, arena.round_id).is_empty(), "unregistered commands rejected")
	reset_pair(hero, boss)
	hero.fury = 55
	hero.cadence = 2
	hero.cadence_time = 4
	hero.cast("blade_guard", 1)
	var state = hero.snapshot()
	var replica = arena.spawn_actor(42, false, Vector3.ZERO)
	replica.apply_snapshot(state, true)
	check(replica.hp == hero.hp and replica.fury == hero.fury and replica.shield == 24 and replica.cadence == 2 and replica.cooldowns == hero.cooldowns, "late-join snapshot includes resources, Cadence, shield and cooldown")
	arena.actors.erase(42)
	replica.queue_free()
	arena.encounter.kind = "rupture"
	arena.encounter.point = hero.position
	arena.encounter.resolve(boss)
	check(hero.hp == 139 and hero.shield == 0, "rupture damage consumes shield before health")
	reset_pair(hero, boss)
	arena.encounter.kind = "lance"
	arena.encounter.origin = Vector3.ZERO
	arena.encounter.direction = Vector3.RIGHT
	hero.position = Vector3(2, 0, 0.4)
	arena.encounter.resolve(boss)
	check(hero.hp == 140, "player outside lance strip takes no damage")
	hero.position = Vector3(2, 0, 0)
	arena.encounter.kind = "lance"
	arena.encounter.resolve(boss)
	check(hero.hp == 118, "lance strip deals twenty-two damage")
	reset_pair(hero, boss)
	arena.encounter.kind = "channel"
	check(arena.encounter.interrupt(hero) == "Cataclismo interrompido!" and arena.encounter.kind.is_empty(), "F interrupts Cataclismo within two meters")
	arena.encounter.kind = "channel"
	check(arena.encounter.interrupt(hero) == "Interrupção em recarga", "interrupt respects sixteen-second server cooldown")
	arena.finish_round("defeat")
	arena.start_round()
	check(hero.hp == 140 and hero.fury == 0 and hero.shield == 0 and hero.cadence == 0 and hero.pending.is_empty() and hero.cooldowns.is_empty(), "new round clears all transient combat state")
	check(arena.encounter.kind.is_empty() and arena.encounter.interrupts.is_empty(), "new round clears encounter warnings and interrupt timers")
	var old_token = arena.round_id
	arena.finish_round("victory")
	check(not arena.accept_command(1, "twin_cross", -1, old_token).is_empty(), "finished encounter rejects damage commands")
	arena.start_round()
	check(not arena.accept_command(1, "twin_cross", -1, old_token).is_empty(), "previous-round commands cannot leak into reset")
	for dimensions in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(960, 540), Vector2i(800, 600)]:
		get_window().size = dimensions
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var viewport = get_viewport().get_visible_rect()
		var fits = true
		for control in arena.hud.skill_buttons:
			var rect = control.get_global_rect()
			fits = fits and viewport.encloses(rect)
		check(fits, "all four 3D skills fit viewport " + str(dimensions))
		check(viewport.encloses(arena.hud.header.get_global_rect()), "3D status header fits viewport " + str(dimensions))
	await get_tree().process_frame
	print("Arena 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)

func reset_pair(hero: Tiagolas3D, boss: Tiagolas3D) -> void:
	hero.reset_combat()
	boss.reset_combat()
	hero.position = Vector3.ZERO
	boss.position = Vector3(0, 0, -1.2)
	hero.target_id = -1
	arena.encounter.reset()
