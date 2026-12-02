extends Node

var failures = 0
var arena

func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func fresh():
	arena.clear_effects()
	arena.remove_actor(1)
	var hero = arena.spawn_actor(1, false, Vector3.ZERO, "Gandalfalo")
	hero.target_id = -1
	arena.selected_arena = "forge"
	arena.phase = "active"
	var boss = arena.actors[-1]
	boss.max_hp = 10000
	boss.reset_combat()
	boss.position = Vector3(0, 0, -2)
	hero.kit.base_crit_chance = 0
	return hero

func advance(hero, seconds: float) -> void:
	for index in ceili(seconds / 0.025):
		hero.server_tick(0.025)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	await get_tree().physics_frame
	var hero = fresh()
	var boss = arena.actors[-1]
	check(hero.max_hp == 110 and hero.fury == 100, "frost mage starts with 110 HP and 100 Mana")
	check(hero.skill_ids() == ["frost_lance", "ice_shatter", "glacial_armor", "blizzard"], "four frost skills own their action slots")
	check(HeroCatalog3D.passive("Gandalfalo").name == "Zero Absoluto", "selection explains the mage passive")
	check(not hero.cast("shadow_bolt", -1).is_empty(), "foreign spells remain unavailable")
	check(not hero.cast("frost_lance", 1).is_empty() and hero.fury == 100, "invalid target spends no Mana")
	boss.position.z = -8
	check(not hero.cast("frost_lance", -1).is_empty(), "frost lance respects range")
	boss.position.z = -2
	check(hero.cast("frost_lance", -1).is_empty() and is_equal_approx(hero.kit.cast_remaining, 0.9), "lance starts a 0.9-second preparation")
	advance(hero, 0.3)
	hero.move_input = Vector2.RIGHT
	advance(hero, 0.1)
	check(hero.kit.cast_id.is_empty() and hero.fury == 100 and hero.cooldowns.is_empty(), "movement cancels preparation without cost or cooldown")
	hero = fresh()
	hero.cast("frost_lance", -1)
	advance(hero, 0.875)
	check(boss.hp == 10000 and hero.fury == 100, "lance cannot deal damage or spend before cast completion")
	advance(hero, 0.025)
	check(boss.hp == 10000 and hero.fury == 90 and hero.kit.projectiles.size() == 1, "completed lance spends Mana but waits for travel")
	advance(hero, 0.3)
	check(boss.hp == 9982 and hero.kit.frost_marks[-1].stacks == 1, "lance hits once for eighteen and applies first frost mark")
	check(is_equal_approx(hero.kit.critical_chance(-1), 0.10), "first mark adds ten percentage points")
	check(not hero.cast("frost_lance", -1).is_empty(), "lance cooldown prevents an immediate recast")
	hero.kit.base_crit_chance = 0.20
	for index in 5:hero.kit.apply_frost(-1)
	check(hero.kit.frost_marks[-1].stacks == 3 and is_equal_approx(hero.kit.critical_chance(-1), 0.50), "frost marks cap at three and fifty percent baseline crit")
	hero.kit.tick(4)
	hero.kit.apply_frost(-1)
	check(is_equal_approx(hero.kit.frost_marks[-1].time, 8), "reapplying frost refreshes its eight-second timer")
	var ally = arena.spawn_actor(42, false, Vector3(1, 0, 0), "Gandalfalo")
	check(is_equal_approx(ally.kit.critical_chance(-1), 0.20) and ally.kit.frost_marks.is_empty(), "a second mage does not inherit another caster's marks")
	hero.kit.tick(8.01)
	check(hero.kit.frost_marks.is_empty() and is_equal_approx(hero.kit.critical_chance(-1), 0.20), "expired marks remove their crit bonus")
	arena.remove_actor(42)
	hero = fresh()
	hero.fury = 50
	check(hero.kit.ice_hit(boss, 10) and boss.hp == 9990 and hero.fury == 50 and hero.kit.crystals == 0, "ordinary damage grants no crit rewards")
	hero.kit.base_crit_chance = 1
	check(hero.kit.ice_hit(boss, 10) and boss.hp == 9970, "critical doubles the actual damage")
	check(hero.fury == 53 and hero.kit.crystals == 1 and hero.kit.critical_hits == 1, "successful crit restores three Mana and generates one crystal")
	for index in 5:hero.kit.ice_hit(boss, 1)
	check(hero.kit.crystals == 3 and hero.kit.critical_hits == 6, "crystals cap at three while subsequent crits still count")
	check(is_equal_approx(hero.kit.crystal_time, 10), "each crit refreshes the crystal lifetime")
	hero.kit.tick(10.01)
	check(hero.kit.crystals == 0 and hero.kit.crystal_time == 0, "unused crystals expire after ten seconds")
	hero = fresh()
	hero.kit.base_crit_chance = 1
	hero.basic_attack()
	advance(hero, 0.3)
	check(boss.hp == 9986 and hero.kit.crystals == 1, "basic ice bolts participate in the critical kit")
	hero = fresh()
	hero.cast("ice_shatter", -1)
	check(boss.hp == 9978 and hero.fury == 85, "unempowered instant Shatter deals twenty-two for fifteen Mana")
	hero = fresh()
	hero.kit.crystals = 1
	hero.kit.crystal_time = 10
	hero.cast("ice_shatter", -1)
	check(boss.hp == 9970 and hero.kit.crystals == 0, "one crystal adds eight damage and is consumed without guaranteeing crit")
	hero = fresh()
	hero.kit.crystals = 2
	hero.kit.crystal_time = 10
	hero.cast("ice_shatter", -1)
	check(boss.hp == 9924 and hero.kit.crystals == 1 and hero.fury == 88, "two crystals force a seventy-six-damage crit and generate the next crystal")
	hero = fresh()
	hero.kit.crystals = 3
	hero.kit.crystal_time = 10
	hero.cast("ice_shatter", -1)
	check(boss.hp == 9908 and hero.kit.crystals == 1, "three crystals produce a ninety-two-damage Shatter")
	hero = fresh()
	hero.kit.base_crit_chance = 0.20
	for index in 3:hero.kit.apply_frost(-1)
	hero.protect(35)
	check(hero.cast("glacial_armor", 1).is_empty() and hero.shield == 24 and hero.fury == 80, "armor grants twenty-four shield for twenty Mana")
	check(is_equal_approx(hero.kit.focus_time, 6) and is_equal_approx(hero.kit.critical_chance(-1), 0.75), "precision adds twenty-five crit points for six seconds")
	advance(hero, 5.05)
	check(hero.shield == 0 and hero.kit.focus_time > 0, "shield expires after five seconds while precision remains")
	check(hero.aux_shield == 35, "personal armor expiration preserves allied protection")
	advance(hero, 1)
	check(hero.kit.focus_time == 0 and is_equal_approx(hero.kit.critical_chance(-1), 0.50), "precision expiration removes only its own bonus")
	hero = fresh()
	check(not hero.cast("blizzard", -1, Vector3(INF, 0, 0)).is_empty() and hero.fury == 100, "invalid ground coordinates cannot spend Mana")
	hero.kit.base_crit_chance = -1 # deterministic non-crits even after frost accumulation
	hero.cast("blizzard", -1, boss.position)
	advance(hero, 1.225)
	check(hero.kit.fields.size() == 1 and boss.hp == 10000, "Blizzard begins only after its 1.2-second cast")
	advance(hero, 6.05)
	check(boss.hp == 9952 and hero.kit.fields.is_empty(), "Blizzard resolves exactly six eight-damage pulses")
	check(hero.kit.frost_marks[-1].stacks == 3, "Blizzard accumulates frost marks on targets inside its radius")
	hero = fresh()
	hero.fury = 50
	hero.kit.base_crit_chance = 1
	hero.cast("blizzard", -1, boss.position)
	advance(hero, 7.25)
	check(boss.hp == 9904 and hero.kit.critical_hits == 6 and hero.kit.crystals == 3, "each Blizzard pulse can crit and build crystals")
	hero = fresh()
	boss.position.z = -5
	hero.cast("blizzard", -1, Vector3.ZERO)
	advance(hero, 7.25)
	check(boss.hp == 10000 and hero.kit.frost_marks.is_empty(), "Blizzard cannot hit or mark targets outside its area")
	hero = fresh()
	hero.kit.base_crit_chance = 1
	hero.fury = 50
	arena.selected_arena = "ruins"
	arena.rules.ward_triggered = true
	arena.rules.conduits = [false, false]
	check(not hero.kit.ice_hit(boss, 18) and hero.kit.crystals == 0 and hero.fury == 50, "invulnerable targets cannot generate crystals or Mana")
	hero = fresh()
	hero.kit.apply_frost(-1)
	hero.kit.crystals = 2
	hero.kit.crystal_time = 8
	hero.cast("glacial_armor", 1)
	var replica = arena.spawn_actor(42, false, Vector3.ZERO, "Gandalfalo")
	replica.apply_snapshot(hero.snapshot(), true)
	check(replica.hero_id == "Gandalfalo" and replica.kit.crystals == 2 and replica.kit.frost_marks[-1].stacks == 1, "snapshot reconstructs mage and owned critical state")
	check(replica.kit.crystal_time == 8 and replica.kit.focus_time == 6 and replica.shield == 24, "snapshot restores resource timers, precision and shield")
	replica.kit.frost_marks[-1].stacks = 3
	check(hero.kit.frost_marks[-1].stacks == 1, "snapshot frost dictionaries cannot mutate the source")
	arena.remove_actor(42)
	hero.cast("frost_lance", -1)
	hero.receive_damage(10000)
	check(hero.kit.crystals == 0 and hero.kit.frost_marks.is_empty() and hero.kit.cast_id.is_empty(), "death clears marks, crystals and unfinished casts")
	hero.reset_combat()
	check(hero.fury == 100 and hero.kit.focus_time == 0 and hero.kit.critical_hits == 0, "round reset restores starting Mana and clears crit state")
	hero.kit.crystals = 2
	arena.finish_round("victory")
	check(hero.kit.crystals == 0 and hero.kit.fields.is_empty(), "round end cannot retain crystals or damaging fields")
	print("Gandalfalo 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
