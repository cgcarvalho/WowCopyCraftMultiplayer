extends Node

var failures = 0
var arena

func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func fresh(id: String):
	arena.clear_effects()
	arena.remove_actor(1)
	var hero = arena.spawn_actor(1, false, Vector3.ZERO, id)
	hero.target_id = -1
	hero.fury = int(HeroCatalog3D.HEROES[id].cap)
	arena.actors[-1].position = Vector3(1.2, 0, 0)
	arena.actors[-1].max_hp = 10000
	arena.actors[-1].reset_combat()
	return hero

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	await get_tree().physics_frame
	for id in HeroCatalog3D.ORDER:
		var hero = fresh(id)
		check(hero.skeleton.find_bone("WeaponR") >= 0 and hero.skeleton.find_bone("WeaponL") >= 0, id + " has animated equipment sockets")
		for skill in hero.skill_ids():
			check(hero.animation_player.has_animation(skill), id + " owns a dedicated clip for " + skill)
			if float(HeroCatalog3D.ability(skill).get("cast", 0)) > 0:
				check(hero.animation_player.has_animation("prepare_" + skill), skill + " has its own casting preparation")
		check(hero.basic_attack() and hero.pose == "attack", id + " starts its own basic attack")
		var serial = hero.pose_serial
		hero.animation_tree.advance(0.4)
		hero.attack_time = 0
		check(hero.basic_attack() and hero.pose_serial > serial, id + " repeated attacks carry a new restart token")
		check(hero.playback.get_current_node() == "attack", id + " repeated attack restarts the skeletal state")
	var hero = fresh("Aurora")
	hero.cast("shadow_bolt", -1)
	hero.server_tick(0.5)
	hero.animation_tree.advance(0.5)
	var replica = arena.spawn_actor(42, false, Vector3.ZERO, "Aurora")
	replica.apply_snapshot(hero.snapshot(), true)
	replica.update_presentation(0)
	var arm = hero.skeleton.find_bone("RightArm")
	check(replica.pose == "prepare_shadow_bolt" and is_equal_approx(replica.pose_duration, 1.0), "late join restores the casting phase and duration")
	check(absf(hero.skeleton.get_bone_pose_rotation(arm).dot(replica.skeleton.get_bone_pose_rotation(arm))) > 0.999, "late join seeks to the actual skeletal casting pose")
	hero.move_input = Vector2.RIGHT
	hero.server_tick(0.1)
	check(hero.pose_time == 0 and hero.kit.cast_id.is_empty(), "moving cancels the casting pose without releasing the spell")
	arena.remove_actor(42)
	hero = fresh("Tiagolas")
	hero.basic_attack()
	hero.move_input = Vector2.RIGHT
	hero.server_tick(0.05)
	hero.update_presentation(0.1)
	hero.animation_tree.advance(0.1)
	check(hero.animation_tree.get("parameters/Movement/blend_amount") > 0.5 and hero.pose == "attack", "walking layers leg movement under the upper-body attack")
	hero.server_tick(0.08)
	check(arena.actors[-1].hp == 9995, "new animation preserves first sword contact at 120 ms")
	hero.server_tick(0.18)
	check(arena.actors[-1].hp == 9990, "new animation preserves the off-hand contact at 300 ms")
	hero = fresh("Charger")
	var ally = arena.spawn_actor(43, false, Vector3(0.5, 0, 0), "Tiagolas")
	ally.hp = 50
	hero.cast("holy_light", 43)
	hero.server_tick(1.2)
	check(arena.effects.any(func(item): return item.node.get_parent() == ally and item.target == 43), "Holy Light effect follows the chosen ally, independent of selected enemy")
	var before = arena.effects.size()
	arena.visual_effect("holy_light", 1, 43, Vector3.ZERO, arena.round_id - 1)
	check(arena.effects.size() == before, "visual events from an old round are rejected")
	arena.remove_actor(43)
	hero = fresh("Teo")
	var point = Vector3(1, 0, 1)
	hero.cast("valve_burst", -1, point)
	hero.server_tick(float(HeroCatalog3D.ability("valve_burst").cast))
	check(arena.effects.any(func(item): return item.point == point and item.node.position == point), "ground magic uses the confirmed location")
	var projectile = preload("res://Scripts/3D/ProjectileFX3D.gd").new()
	projectile.arena = arena
	projectile.source_id = 1
	projectile.target_id = -1
	projectile.token = arena.round_id
	projectile.duration = 0.3
	projectile.position = hero.weapon_position()
	arena.add_child(projectile)
	var health = arena.actors[-1].hp
	projectile._process(0.3)
	check(arena.actors[-1].hp == health and projectile.is_queued_for_deletion(), "visual projectiles have no damage authority and expire at the contact time")
	arena.clear_effects()
	check(arena.effects.is_empty(), "round cleanup removes transient spell effects")
	hero = fresh("Tiagolas")
	hero.receive_damage(99999)
	hero.animation_tree.advance(0.6)
	var hips = hero.skeleton.find_bone("Hips")
	check(hero.skeleton.get_bone_pose_rotation(hips).get_angle() > 0.7, "death falls at its native speed rather than stretching across the hold timer")
	hero.server_tick(1.0)
	hero.animation_tree.advance(0.4)
	var corpse = arena.spawn_actor(44, false, Vector3.ZERO, "Tiagolas")
	corpse.apply_snapshot(hero.snapshot(), true)
	corpse.update_presentation(0)
	check(absf(hero.skeleton.get_bone_pose_rotation(hips).dot(corpse.skeleton.get_bone_pose_rotation(hips))) > 0.999, "late join restores progress through an existing death pose")
	print("Combat animation 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
