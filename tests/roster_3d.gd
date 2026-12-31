extends Node

var arena: Node3D
var failures = 0

func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func fresh(id: String):
	arena.remove_actor(1)
	var hero = arena.spawn_actor(1, false, Vector3.ZERO, id)
	hero.target_id = -1
	var boss = arena.actors[-1]
	boss.max_hp = 2000
	boss.reset_combat()
	boss.position = Vector3(0, 0, -0.8)
	return hero

func advance(hero, duration: float) -> void:
	for index in ceili(duration / 0.025):
		hero.server_tick(0.025)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	await get_tree().physics_frame
	for id in HeroCatalog3D.ORDER:
		var hero = fresh(id)
		check(hero.max_hp == HeroCatalog3D.HEROES[id].hp and hero.fury == HeroCatalog3D.HEROES[id].start, id + " starts with class health and resource")
		var skeletons = hero.visual.find_children("*", "Skeleton3D", true, false)
		check(not skeletons.is_empty() and skeletons[0].get_bone_count() >= 16, id + " has a genuine skinned skeleton")
		var skinned = false
		for mesh in hero.visual.find_children("*", "MeshInstance3D", true, false):
			if mesh.skin != null and mesh.skin.get_bind_count() >= 16:
				skinned = true
		check(skinned, id + " mesh is bound to the humanoid skeleton")
		check(hero.animation_player.has_animation("run") and hero.animation_player.has_animation("death") and hero.animation_tree.active, id + " has movement and combat animation")
		check(hero.skill_ids().size() == 4 and hero.snapshot().hero == id, id + " owns four skills and includes class in snapshot")
		if id != "Tiagolas":
			check(not hero.cast("twin_cross", -1).is_empty(), id + " cannot use another class kit")
	var hero = fresh("Aurora")
	var boss = arena.actors[-1]
	var collision = hero.get_child(0) as CollisionShape3D
	check(is_equal_approx(collision.shape.height, 1.18) and is_equal_approx(hero.nameplate.position.y, 1.53), "Aurora child height aligns collision and nameplate")
	check(hero.effect_height() < 0.7, "Aurora spell presentation originates at child height")
	check(hero.cast("shadow_bolt", -1).is_empty() and hero.kit.cast_remaining == 1, "Aurora begins one-second Shadow Bolt cast")
	hero.move_input = Vector2.RIGHT
	advance(hero, 0.1)
	check(hero.kit.cast_id.is_empty() and hero.fury == 100 and not hero.cooldowns.has("shadow_bolt"), "moving cancels unfinished cast without resource or cooldown loss")
	hero = fresh("Aurora")
	hero.cast("shadow_bolt", -1)
	advance(hero, 1.4)
	check(boss.hp == 1990 and hero.fury >= 90 and hero.cooldowns.has("shadow_bolt"), "Shadow Bolt completes, spends Mana and hits once")
	hero = fresh("Aurora")
	hero.cast("corruption", -1)
	hero.cast("curse_of_death", -1)
	advance(hero, 2.05)
	check(boss.hp == 1992 and hero.kit.dots.size() == 2, "Aurora combines two independent damage-over-time effects")
	hero.cooldowns.clear()
	hero.cast("corruption", -1)
	check(hero.kit.dots.size() == 2, "reapplying own Corruption refreshes rather than duplicates")
	hero = fresh("Aurora")
	hero.cast("corruption", -1)
	hero.cast("curse_of_death", -1)
	hero.cast("soul_reap", -1)
	advance(hero, 1.3)
	check(boss.hp == 1927, "Soul Reap gains twelve damage per owned DoT, plus scheduled ticks")
	hero = fresh("Aurora")
	hero.kit.proc_chance = 1
	hero.cast("corruption", -1)
	advance(hero, 1.05)
	hero.cooldowns.shadow_bolt = 3.0
	check(hero.kit.shadow_ready and hero.cast("shadow_bolt", -1).is_empty() and hero.kit.cast_id.is_empty() and not hero.kit.shadow_ready, "Dot Master bypasses cast and cooldown only when consumed by valid Shadow Bolt")
	hero = fresh("SirGura")
	hero.basic_attack()
	advance(hero, 0.2)
	check(boss.hp == 1990 and hero.fury == 12 and hero.kit.momentum == 1, "Sir Gura basic grants twelve Rage and one Momentum")
	hero.fury = 100
	hero.cast("cleave", -1)
	check(boss.hp == 1965 and hero.fury == 75, "Cleave applies current Momentum to twenty-four base damage")
	hero.hp = 80
	hero.cast("second_wind", 1)
	check(hero.hp == 110 and hero.aux_shield == 15 and hero.fury == 45, "Second Wind heals thirty and grants fifteen protection")
	hero = fresh("SirGura")
	hero.fury = 80
	hero.cast("bladestorm", 1)
	advance(hero, 6.05)
	check(boss.hp == 1928 and hero.kit.fields.is_empty() and hero.fury == 0, "Bladestorm resolves six twelve-damage pulses")
	hero = fresh("SirGura")
	hero.position.z = 3.5
	check(hero.cast("charge", -1).is_empty(), "Sir Gura Charge accepts target within five meters")
	advance(hero, 1.1)
	check(boss.hp == 1984 and hero.fury == 15, "Charge collision approach hits for sixteen and generates fifteen Rage")
	hero = fresh("Charger")
	var ally = arena.spawn_actor(42, false, Vector3(0.5, 0, 0))
	ally.hp = 50
	check(hero.cast("holy_light", 42).is_empty(), "Holy Light accepts an allied target")
	advance(hero, 1.3)
	check(ally.hp == 87 and hero.fury == 1 and hero.total_healing == 37, "Holy Light includes Aura healing bonus and spends one Holy Power")
	hero.cast("judgement", -1)
	advance(hero, 0.2)
	check(boss.hp == 1976 and hero.fury == 2, "Judgement generates one Holy Power on actual impact")
	var before = ally.hp
	arena.hit(boss, ally, 20)
	check(ally.hp == before - 19, "Charger Aura reduces nearby ally damage by five percent")
	ally.position.x = 5
	before = ally.hp
	arena.hit(boss, ally, 20)
	check(ally.hp == before - 20, "Aura reduction disappears outside 2.2 meters")
	ally.position.x = 0.5
	hero.fury = 5
	hero.hp = 50
	ally.hp = 50
	hero.cast("divine_dawn", 1)
	advance(hero, 0.9)
	check(hero.hp == 96 and ally.hp == 96 and ally.aux_shield == 35 and hero.aux_shield == 35 and boss.hp == 1941, "Divine Dawn heals and shields allies while damaging enemies")
	hero = fresh("Charger")
	hero.fury = 2
	hero.cast("consecration", 1)
	advance(hero, 8.05)
	check(boss.hp == 1944 and hero.kit.fields.is_empty(), "Consecration remains on ground for eight damage/healing ticks")
	arena.remove_actor(42)
	hero = fresh("Lulu")
	hero.cast("aimed_shot", -1)
	advance(hero, 1.3)
	check(boss.hp == 1963 and hero.kit.steady_time >= 1, "Aimed Shot gains fifteen-percent Steady Aim after standing still")
	hero = fresh("Lulu")
	hero.cast("poison_arrow", -1)
	hero.move_input = Vector2(0.2, 0)
	advance(hero, 8.6)
	check(boss.hp == 1960 and hero.kit.dots.is_empty(), "Poison Arrow deals eight initial plus eight four-damage ticks")
	hero = fresh("Lulu")
	var extra_a = arena.spawn_actor(-2, true, Vector3(0.5, 0, -0.8))
	var extra_b = arena.spawn_actor(-3, true, Vector3(-0.5, 0, -0.8))
	hero.cast("multishot", -1)
	advance(hero, 0.4)
	check(boss.hp == 1982 and extra_a.hp == extra_a.max_hp - 18 and extra_b.hp == extra_b.max_hp - 18, "Multi-Shot hits at most three nearby targets")
	arena.remove_actor(-2)
	arena.remove_actor(-3)
	hero = fresh("Lulu")
	check(not hero.cast("arrow_rain", -1, Vector3(NAN, 0, 0)).is_empty() and hero.fury == 100, "invalid ground coordinates are rejected without spending")
	hero.cast("arrow_rain", -1, boss.position)
	advance(hero, 0.65)
	hero.move_input = Vector2(0.2, 0)
	advance(hero, 7.1)
	check(boss.hp == 1916 and hero.kit.fields.is_empty(), "Arrow Rain resolves seven pulses in the chosen ground area")
	hero = fresh("Teo")
	hero.fury = 60
	check(hero.cast("overload", 1).contains("Baliza") and hero.fury == 60, "Overload requires an active nearby beacon")
	hero.fury = 20
	hero.cast("field_beacon", -1, boss.position)
	check(hero.fury == 0 and hero.kit.beacon_time == 10, "Field Beacon spends twenty Pressure and activates for ten seconds")
	for index in 3:
		hero.attack_time = 0
		hero.basic_attack()
		advance(hero, 0.2)
	check(boss.hp == 1965 and hero.fury == 26 and hero.kit.circuit == 0, "three basics inside Beacon trigger fourteen bonus damage and five Pressure")
	hero.cast("rivet_shot", -1)
	advance(hero, 0.6)
	check(boss.hp == 1949 and hero.fury == 44, "Rivet Shot hits for sixteen and generates eighteen Pressure")
	hero.cast("valve_burst", -1, boss.position)
	advance(hero, 0.55)
	check(boss.hp == 1918 and hero.fury == 16, "Valve Burst deals thirty-one when centered in own Beacon")
	hero.fury = 60
	hero.cast("overload", 1)
	advance(hero, 5.7)
	check(boss.hp == 1870 and hero.kit.fields.is_empty() and hero.fury == 0, "Overload resolves exactly four twelve-damage pulses")
	hero = fresh("Teo")
	hero.fury = 100
	hero.cast("field_beacon", -1, Vector3.ZERO)
	hero.kit.circuit = 2
	advance(hero, 10.1)
	check(hero.kit.beacon_time == 0 and hero.kit.circuit == 0, "beacon expiry clears Circuit progress")
	hero = fresh("Charger")
	# Explicit legacy actor fixture: retired heroes cannot be selected through UI or RPC.
	var tiagolas = arena.spawn_actor(42, false, Vector3(0.5, 0, 0), "Tiagolas")
	tiagolas.fury = 30
	tiagolas.cast("blade_guard", 42)
	tiagolas.protect(35)
	arena.hit(boss, tiagolas, 20)
	check(tiagolas.riposte and tiagolas.shield == 24 and tiagolas.aux_shield == 16, "external protection does not trigger Tiagolas's own guard riposte")
	arena.remove_actor(42)
	hero = fresh("Teo")
	hero.cast("field_beacon", -1, Vector3.ZERO)
	var state = hero.snapshot()
	var replica = arena.spawn_actor(42, false, Vector3.ZERO, "Teo")
	replica.apply_snapshot(state, true)
	check(replica.hero_id == "Teo" and replica.kit.beacon_time == 10 and replica.fury == 0, "class snapshot restores Engineer device and resource")
	arena.remove_actor(42)
	hero.receive_damage(999)
	check(hero.kit.beacon_time == 0 and hero.kit.fields.is_empty(), "death removes class fields, projectiles and devices")
	arena.finish_round("defeat")
	arena.start_round()
	check(hero.hp == 115 and hero.fury == 20 and hero.kit.beacon_time == 0, "round reset restores selected class and its initial resource")
	check(not arena.apply_hero(1, "Aurora"), "live players cannot switch classes during combat")
	arena.phase = "lobby"
	check(arena.apply_hero(1, "Aurora") and arena.actors[1].hero_id == "Aurora", "lobby class selection replaces actor kit and visual")
	check(not arena.apply_hero(1, "Unknown"), "server rejects unknown class IDs")
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 600), Vector2i(960, 540)]:
		get_window().size = dimensions
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		arena.phase = "menu"
		await get_tree().process_frame
		check(get_viewport().get_visible_rect().encloses(arena.hud.menu.get_global_rect()), "class carousel fits viewport " + str(dimensions))
	print("3D roster failures: ", failures)
	get_tree().quit(1 if failures else 0)
