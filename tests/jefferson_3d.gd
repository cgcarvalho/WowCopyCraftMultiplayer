extends Node

var failures = 0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.encounter.set_process(false)
	await get_tree().physics_frame
	var boss: Tiagolas3D = arena.actors[-1]
	var hero: Tiagolas3D = arena.actors[1]
	var encounter = arena.encounter
	check(boss.skeleton != null and boss.skeleton.get_bone_count() == 20, "Jefferson replaces the sentinel with a 20-bone rig")
	check(boss.visual.find_children("*", "MeshInstance3D", true, false).size() >= 2, "robe and staff import as separate skinned meshes")
	check(HeroCatalog3D.model_height("Jefferson") == 2.65 and not HeroCatalog3D.ORDER.has("Jefferson") and not HeroCatalog3D.HEROES.has("Jefferson"), "boss has its own height without entering player selection")
	for clip in ["idle", "run", "attack", "prepare_rupture", "rupture", "prepare_lance", "lance", "prepare_channel", "channel", "interrupted", "hit", "death"]:
		check(boss.animation_player.has_animation(clip) and boss.animation_player.get_animation(clip).get_track_count() > 0, "Jefferson skeletal clip: " + clip)
	check(boss.skeleton.find_bone("WeaponL") >= 0 and boss.skeleton.find_bone("WeaponR") >= 0, "both magic sockets are imported")
	hero.position = Vector3(0, 0, -1)
	boss.position = Vector3.ZERO
	encounter.cast_cooldown = 999
	encounter.melee_cooldown = 0
	encounter.server_tick(0.01)
	check(hero.hp == hero.max_hp-8 and boss.pose == "attack", "boss melee retains eight damage and plays its dedicated gesture")
	hero.reset_combat()
	encounter.begin_cast("rupture", boss, hero)
	check(boss.pose == "prepare_rupture" and boss.pose_duration == 2 and encounter.remaining == 2, "rupture preparation matches the two-second warning")
	encounter._process(0)
	check(encounter.warning != null and is_equal_approx(encounter.warning.fill.mesh.top_radius, 1.15), "rupture warning preserves the exact damage radius")
	var locked = encounter.point
	hero.position = Vector3(3, 0, -1)
	boss.server_tick(1)
	encounter.server_tick(1)
	check(encounter.point == locked and hero.hp == hero.max_hp, "rupture locks its original point and cannot damage during preparation")
	var replica = arena.spawn_actor(-99, true, boss.position)
	replica.apply_snapshot(boss.snapshot(), true)
	replica.update_presentation(0)
	var arm = boss.skeleton.find_bone("RightArm")
	# Advance through the normal crossfade before comparing a late join's seek.
	for frame in 100:
		boss.animation_tree.advance(0.01)
	check(replica.pose == "prepare_rupture" and replica.pose_duration == 2 and replica.pose_time == 1, "late-join snapshot retains the boss cast duration and elapsed time")
	var reference = boss.skeleton.get_bone_pose_rotation(arm)
	check(is_equal_approx(boss.playback.get_current_play_position(), 1.0), "cast crossfade preserves the authoritative animation clock")
	check(reference.is_equal_approx(replica.skeleton.get_bone_pose_rotation(arm)), "late arrival seeks to the existing boss bone pose")
	arena.remove_actor(-99)
	encounter.server_tick(1)
	check(hero.hp == hero.max_hp and boss.pose == "rupture" and encounter.warning == null, "escaping rupture avoids damage while release replaces its warning")
	hero.position = Vector3(0, 0, -1)
	encounter.begin_cast("rupture", boss, hero)
	encounter.server_tick(2)
	check(hero.hp == hero.max_hp-25, "standing in rupture receives twenty-five damage exactly once")
	encounter.resolve(boss)
	check(hero.hp == hero.max_hp-25, "duplicate spell resolution cannot apply another hit")
	hero.reset_combat()
	hero.position = Vector3(0, 0, -2)
	encounter.begin_cast("lance", boss, hero)
	encounter._process(0)
	check(boss.pose == "prepare_lance" and encounter.warning.fill.mesh.size == Vector3(0.64, 0.012, 7), "lance gesture and warning match its strip geometry")
	hero.position.x = 0.33
	encounter.server_tick(1.6)
	check(hero.hp == hero.max_hp and boss.pose == "lance", "stepping outside the lance strip avoids its release")
	hero.position = Vector3(0, 0, -2)
	encounter.begin_cast("lance", boss, hero)
	hero.position.x = 0.31
	encounter.server_tick(1.6)
	check(hero.hp == hero.max_hp-22, "inside edge of lance still receives twenty-two damage")
	hero.reset_combat()
	hero.position = Vector3(8, 0, 0)
	encounter.begin_cast("channel", boss, hero)
	encounter.server_tick(4)
	check(hero.hp == hero.max_hp-25 and boss.pose == "channel", "Cataclysm remains a global twenty-five-damage spell")
	hero.reset_combat()
	encounter.reset()
	hero.position = Vector3(0, 0, -1.5)
	encounter.begin_cast("channel", boss, hero)
	encounter._process(0)
	check(boss.pose == "prepare_channel" and boss.pose_duration == 4, "Cataclysm uses its complete four-second skeletal charge")
	check(encounter.interrupt(hero) == "Cataclismo interrompido!" and boss.pose == "interrupted", "successful interruption plays boss recoil")
	check(encounter.kind.is_empty() and encounter.warning == null and hero.hp == hero.max_hp, "interruption immediately clears warning and prevents global damage")
	check(encounter.interrupt(hero) == "Interrupção em recarga", "interrupt still respects the server cooldown")
	encounter.begin_cast("channel", boss, hero)
	encounter.reset()
	check(boss.pose == "idle" and boss.pose_time == 0, "round reset also cancels an unfinished cast pose")
	encounter.begin_cast("rupture", boss, hero)
	encounter._process(0)
	boss.receive_damage(9999)
	encounter.resolve(boss)
	check(boss.pose == "death" and encounter.kind.is_empty() and encounter.warning == null and hero.hp == hero.max_hp, "boss death cancels the pending spell and removes its warning")
	await get_tree().process_frame
	print("Jefferson 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
