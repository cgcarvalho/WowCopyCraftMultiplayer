extends Node

const Icons = preload("res://Scripts/3D/SkillIcons3D.gd")
var failures = 0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures += 1
		push_error("FAIL: "+title)

func fresh(id: String):
	arena.disconnect_game()
	arena.select_hero(id)
	arena.start_solo()
	var hero = arena.actors[1]
	hero.position = arena.actors[-1].position+Vector3(0,0,1)
	return hero

func prepare(hero) -> void:
	hero.reset_combat()
	hero.fury = int(HeroCatalog3D.HEROES[hero.hero_id].cap)
	if hero.hero_id=="Teo":
		hero.kit.beacon = hero.position
		hero.kit.beacon_time = 10
	arena.hud._process(0)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	get_window().size = Vector2i(1280,720)
	await get_tree().process_frame
	var bar = arena.hud.cast_bar
	check(not bar.visible,"cast bar is absent from the menu")
	var timed = 0
	var instant = 0
	for hero_id in HeroCatalog3D.ORDER:
		var hero = fresh(hero_id)
		for id in hero.skill_ids():
			prepare(hero)
			if id=="virt_encore":hero.kit.remember("virt_note",-1,16,7)
			var skill = HeroCatalog3D.ability(id)
			var target = hero.actor_id if skill.mode in ["ALLY","SELF"] else -1
			var cost_before = hero.fury
			check(hero.cast(id,target,arena.actors[-1].position).is_empty(),"production cast accepts "+id)
			arena.hud._process(0)
			if float(skill.cast)>0:
				timed += 1
				check(bar.visible and bar.skill_id==id and is_equal_approx(bar.duration,skill.cast),"timed skill uses its actual duration: "+id)
				check(bar.icon.texture==Icons.icon(id) and bar.name_label.text==skill.name and bar.accent==Color(HeroCatalog3D.HEROES[hero_id].color),"icon, name and class color match "+id)
				check(is_zero_approx(bar.ratio) and hero.fury==cost_before and not hero.cooldowns.has(id),"cast starts empty without prematurely spending resources: "+id)
				hero.kit.tick(float(skill.cast)*.5)
				arena.hud._process(0)
				check(bar.ratio>.49 and bar.ratio<.51 and bar.remaining>0 and not bar.time_label.text.is_empty(),"cast fills as the authoritative timer advances: "+id)
				hero.kit.tick(float(skill.cast)*.5+.001)
				arena.hud._process(0)
				check(not bar.visible and hero.cooldowns.has(id),"completion hides the bar and commits "+id)
			else:
				instant += 1
				check(not bar.visible,"instant ability does not show a cast bar: "+id)
	var expected_timed = 0
	for hero_id in HeroCatalog3D.ORDER:
		for id in HeroCatalog3D.HEROES[hero_id].skills:
			if float(HeroCatalog3D.ability(id).cast) > 0:
				expected_timed += 1
	check(timed==expected_timed and timed+instant==HeroCatalog3D.ORDER.size()*4,"all timed and instant class skills are covered")
	var hero = fresh("Aurora")
	prepare(hero)
	check(hero.cast("shadow_bolt",-1).is_empty(),"movement test starts a real spell")
	hero.kit.tick(.25)
	arena.hud._process(0)
	check(bar.visible and bar.ratio>0,"movement test observes an active cast")
	hero.move_input = Vector2.RIGHT
	hero.kit.tick(.01)
	arena.hud._process(0)
	check(not bar.visible and not hero.cooldowns.has("shadow_bolt") and hero.fury==100,"movement cancellation removes the bar without spending mana or cooldown")
	prepare(hero)
	hero.kit.shadow_ready = true
	hero.cooldowns.shadow_bolt = 3
	check(hero.cast("shadow_bolt",-1).is_empty(),"Dot Master can consume its real instant proc")
	arena.hud._process(0)
	check(not bar.visible and hero.kit.cast_id.is_empty() and not hero.kit.shadow_ready,"instant Shadow Bolt proc never flashes a cast bar")
	prepare(hero)
	hero.cast("shadow_bolt",-1)
	hero.hp = 0
	arena.hud._process(0)
	check(not bar.visible,"death clears a pending cast from the HUD")
	prepare(hero)
	hero.cast("shadow_bolt",-1)
	arena.phase = "victory"
	arena.hud._process(0)
	check(not bar.visible,"round results cannot display a stale cast")
	arena.phase = "active"
	for dimensions in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size = dimensions
		for frame in 5:await get_tree().process_frame
		arena.hud._process(0)
		check(bar.visible and get_viewport().get_visible_rect().encloses(bar.get_global_rect()),"cast panel fits supported window "+str(dimensions))
		check(bar.get_global_rect().position.y>=arena.hud.player_status.get_global_rect().end.y,"cast panel sits below player mana and passive at "+str(dimensions))
		check(bar.name_label.get_rect().end.x<=bar.time_label.position.x and bar.get_rect().size.x>=bar.time_label.get_rect().end.x,"skill name and countdown have separate space at "+str(dimensions))
	check(bar.mouse_filter==Control.MOUSE_FILTER_IGNORE and bar.get_children().all(func(control):return control.mouse_filter==Control.MOUSE_FILTER_IGNORE),"cast display passes combat clicks through the panel and every child")
	arena.disconnect_game()
	arena.hud._process(0)
	check(not bar.visible and bar.skill_id.is_empty() and bar.icon.texture==null,"disconnect removes cast identity and artwork")
	hero = fresh("Tiagolas")
	arena.hud._process(0)
	check(not bar.visible,"switching back to an instant-only class leaves no stale bar")
	print("Cast bar 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
