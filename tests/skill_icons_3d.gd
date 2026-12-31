extends Node

const Icons=preload("res://Scripts/3D/SkillIcons3D.gd")
var failures=0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures+=1
		push_error("FAIL: "+title)

func fresh(hero: String):
	arena.disconnect_game()
	arena.select_hero(hero)
	arena.start_solo()
	arena.actors[1].fury=int(HeroCatalog3D.HEROES[hero].cap)
	arena.hud._process(0)
	return arena.actors[1]

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	get_window().size=Vector2i(1280,720)
	await get_tree().process_frame
	var count=0
	for hero_id in HeroCatalog3D.ORDER:
		fresh(hero_id)
		var regions: Array = []
		for index in 4:
			var id=HeroCatalog3D.HEROES[hero_id].skills[index]
			var slot=arena.hud.skill_buttons[index]
			var icon=Icons.icon(id) as AtlasTexture
			var declared=TalentTree3D.ability(id).get("icon",hero_id+":0").split(":")[0]
			check(icon!=null and icon.atlas.resource_path.ends_with("/"+declared+".png"),"catalogued class or specialization artwork exists for "+id)
			check(slot.skill_id==id and slot.caption.text==HeroCatalog3D.ability(id).name and slot.key_label.text==["1","2","3","R"][index],"art, title and shortcut match "+id)
			if icon!=null:
				regions.append(icon.region)
				check(icon.atlas.get_size().x>=1024 and icon.region.size.x==icon.region.size.y,"high resolution square artwork for "+id)
			count+=1
		check(regions.size()==4 and regions[0]!=regions[1] and regions[0]!=regions[2] and regions[0]!=regions[3] and regions[1]!=regions[2] and regions[1]!=regions[3] and regions[2]!=regions[3],hero_id+" has four distinct icons")
	check(count==HeroCatalog3D.ORDER.size()*4,"all class abilities have been checked")
	check(Icons.icon("invalid_skill")==null,"unknown skill cannot silently display another ability's icon")
	var hero=fresh("SirGura")
	var boss=arena.actors[-1]
	hero.position=boss.position+Vector3(0,0,1)
	var hp=boss.hp
	arena.hud.skill_buttons[1].pressed.emit()
	arena.hud._process(0)
	check(boss.hp<hp and hero.cooldowns.has("cleave"),"clicking an icon follows the production skill command path")
	var slot=arena.hud.skill_buttons[1]
	check(slot.disabled and slot.cooldown_cover.visible and slot.cooldown_label.text=="5s" and is_equal_approx(slot.cooldown_fraction,1),"cooldown is visible immediately after use")
	hero.cooldowns.cleave=2.4
	arena.hud._process(0)
	check(slot.cooldown_label.text=="2.4s","short cooldowns display tenths")
	hero.cooldowns.clear()
	arena.hud._process(0)
	check(not slot.disabled and not slot.cooldown_cover.visible and slot.cooldown_label.text.is_empty(),"ready skills clear the cooldown mask and timer")
	hero=fresh("Aurora")
	arena.hud.skill_buttons[1].pressed.emit()
	arena.actor_bars.refresh()
	check(hero.kit.dots.size()==1 and hero.kit.dots[0].id=="corruption","reused button routes to the newly selected class")
	check(arena.actors[-1].nameplate.card.dot_badges["1:corruption"].icon.texture==arena.hud.skill_buttons[1].sprite.texture,"DoT indicator and action bar use identical artwork")
	hero.fury=10
	hero.cooldowns.shadow_bolt=3
	hero.kit.shadow_ready=true
	arena.hud._process(0)
	check(not arena.hud.skill_buttons[0].disabled and not arena.hud.skill_buttons[0].cooldown_cover.visible,"Dot Master proc visibly overrides the Shadow Bolt cooldown")
	while Time.get_ticks_msec()-int(arena.command_seen.get(1,0))<110:
		await get_tree().process_frame
	arena.hud.skill_buttons[0].pressed.emit()
	check(not hero.kit.shadow_ready and hero.fury==0 and hero.kit.projectiles.size()==1,"proc icon fires the real instant spell while retaining its Mana cost")
	hero=fresh("Charger")
	hero.fury=0
	arena.hud._process(0)
	slot=arena.hud.skill_buttons[0]
	check(slot.disabled and slot.sprite.texture!=null and slot.cost_label.text=="Sem Poder sagrado","insufficient resource keeps the icon identifiable and explains availability")
	check(slot.caption.modulate==Color.WHITE and slot.key_label.modulate==Color.WHITE,"unavailable skills keep names and shortcuts readable")
	hero=fresh("Lulu")
	arena.hud.skill_buttons[3].pressed.emit()
	arena.hud._process(0)
	check(arena.aiming_skill=="arrow_rain" and arena.hud.skill_buttons[3].cost_label.text=="Escolha o chão","ground skills retain their aim interaction and visual state")
	var cancel=InputEventAction.new()
	cancel.action="ui_cancel";cancel.pressed=true
	arena._unhandled_input(cancel)
	check(arena.aiming_skill.is_empty(),"ground aim cancellation remains available")
	arena.hud.attack_button.pressed.emit()
	arena.hud._process(0)
	check(arena.local_attacking and arena.hud.attack_button.cost_label.text=="Ativo","attack icon retains its toggle and state")
	check(arena.hud.attack_button.sprite.texture==Icons.icon("basic_ranged"),"ranged classes have an appropriate basic attack symbol")
	hero=fresh("SirGura")
	boss=arena.actors[-1]
	hero.position=boss.position+Vector3(0,0,1)
	arena.encounter.begin_cast("channel",boss,hero)
	arena.hud.interrupt_button.pressed.emit()
	arena.hud._process(0)
	check(arena.encounter.kind.is_empty() and arena.hud.interrupt_button.disabled and arena.hud.interrupt_button.cooldown_cover.visible,"interrupt icon performs the real interrupt and displays its cooldown")
	check(arena.hud.attack_button.sprite.texture==Icons.icon("basic_melee"),"melee classes have their own basic attack symbol")
	hero.hp=0
	arena.hud._process(0)
	check(arena.hud.skill_buttons.all(func(button):return button.disabled) and arena.hud.attack_button.disabled and arena.hud.interrupt_button.disabled,"defeated player has no misleading available actions")
	hero=fresh("Teo")
	check(arena.hud.skill_buttons[3].disabled and arena.hud.skill_buttons[3].cost_label.text=="Requer Baliza","Overload icon explains its missing beacon requirement")
	hero.kit.beacon=hero.position
	hero.kit.beacon_time=10
	arena.hud._process(0)
	check(not arena.hud.skill_buttons[3].disabled,"nearby active beacon enables the Overload icon")
	for dimensions in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size=dimensions
		for frame in 4:await get_tree().process_frame
		arena.hud._process(0)
		var viewport=get_viewport().get_visible_rect()
		var fits=true
		for button in arena.hud.skill_buttons+[arena.hud.attack_button,arena.hud.interrupt_button]:
			fits=fits and viewport.encloses(button.get_global_rect()) and button.sprite.size.x==button.sprite.size.y
		check(fits,"all six action icons fit and stay square at "+str(dimensions))
		check(arena.hud.skill_bar.columns==6,"supported window retains one action row at "+str(dimensions))
	print("Skill icons 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
