extends Node

var failures = 0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures+=1
		push_error("FAIL: "+title)

func refresh(delta: float = 0) -> void:
	arena.actor_bars.refresh(delta)
	arena.hud._process(delta)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	# Keep this low-level HP fixture independent from the front door's default hero.
	arena.selected_hero="Tiagolas"
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	get_window().size=Vector2i(1280,720)
	await get_tree().process_frame
	arena.update_camera(1)
	var hero = arena.actors[1]
	var boss = arena.actors[-1]
	refresh()
	var card = hero.nameplate.card
	check(card.visible and card.value_label.text=="140 / 140","local overhead health is visible and numerically correct")
	check(card.name_label.text.contains("Você") and card.color==card.SELF_COLOR,"local player is identified by name and color")
	check(card.mouse_filter==Control.MOUSE_FILTER_IGNORE and card.value_label.mouse_filter==Control.MOUSE_FILTER_IGNORE,"health bars do not intercept combat clicks")
	var width = card.size.x
	for zoom in [8.0,19.0]:
		arena.zoom=zoom
		arena.update_camera(1)
		refresh()
		check(card.size.x==width,"zoom preserves legible health bar width at "+str(zoom))
	hero.hp=70
	refresh(.1)
	check(is_equal_approx(card.hp_ratio,.5) and card.value_label.text=="70 / 140","health fill and numbers react immediately to damage")
	check(card.trail_ratio>card.hp_ratio,"lost-health trail is separate from the current HP fill")
	refresh(1)
	check(is_equal_approx(card.trail_ratio,card.hp_ratio),"damage trail settles to the authoritative health value")
	hero.hp=100
	refresh()
	check(is_equal_approx(card.hp_ratio,100.0/140) and card.trail_ratio==card.hp_ratio,"healing updates both health layers without a false damage trail")
	hero.shield=24
	hero.aux_shield=12
	refresh()
	check(card.shield_label.text=="Escudo +36" and is_equal_approx(card.shield_ratio,36.0/140),"both shield sources appear separately from HP")
	check(arena.hud.player_vitals.value_label.text==card.value_label.text and arena.hud.player_vitals.shield_label.text==card.shield_label.text,"HUD and overhead bars agree on life and shield")
	hero.shield=0
	hero.aux_shield=0
	refresh()
	check(not card.shield_label.visible and card.shield_ratio==0,"expired shield does not leave a stale indicator")
	var data=hero.snapshot()
	data.hp=42;data.max_hp=150;data.shield=18
	hero.apply_snapshot(data,true)
	refresh()
	check(card.value_label.text=="42 / 150" and is_equal_approx(card.hp_ratio,.28),"replicated HP and maximum health are reflected without local estimation")
	check(card.shield_label.text=="Escudo +18","replicated protection reaches the health display")
	arena.round_id+=1
	hero.hp=75
	refresh()
	check(card.hp_ratio==card.trail_ratio,"new round clears stale damage animation")
	var ally=arena.spawn_actor(2,false,hero.position,"Aurora")
	refresh()
	check(ally.nameplate.card.name_label.text.contains("Aliado") and ally.nameplate.card.color==card.ALLY_COLOR,"allied player has a distinct label and color")
	check(is_equal_approx(ally.nameplate.position.y,1.53),"Aurora nameplate remains aligned with her smaller model")
	check(not card.get_rect().intersects(ally.nameplate.card.get_rect()),"nearby player health bars do not overlap")
	check(card.connector.visible or ally.nameplate.card.connector.visible,"displaced nameplate keeps a visual link to its character")
	arena.local_target=-1
	refresh()
	check(arena.hud.boss_vitals.highlighted and arena.hud.boss_vitals.color==card.ENEMY_COLOR and not boss.nameplate.card.visible,"selected boss uses one highlighted header health frame")
	arena.hud.hide(); arena.actor_bars.refresh()
	check(boss.nameplate.card.visible and boss.nameplate.card.highlighted,"hiding the HUD restores the boss's world health frame")
	arena.hud.show()
	boss.set_dormant(true)
	refresh()
	check(not boss.nameplate.card.visible and not arena.hud.boss_vitals.visible,"dormant Coliseum boss has no floating or HUD health bar")
	boss.set_dormant(false)
	hero.hp=0
	refresh()
	check(card.hp_ratio==0 and card.trail_ratio==0 and card.name_label.text.contains("Caído"),"defeated player shows zero HP and an explicit state")
	hero.hp=100
	hero.hide()
	refresh()
	check(not card.visible,"hidden actors do not leave floating health bars")
	hero.show()
	hero.nameplate.hide()
	refresh()
	check(not card.visible,"showcases can explicitly hide overhead health bars")
	hero.nameplate.show()
	hero.position=arena.camera.position+arena.camera.global_basis.z*3
	refresh()
	check(not card.visible,"actors behind the camera have no screen-space bar")
	hero.position=Vector3(10000,0,0)
	refresh()
	check(not card.visible,"offscreen actors do not produce edge-clamped ghost bars")
	hero.position=Vector3.ZERO
	for size_ in [Vector2i(1280,720),Vector2i(800,600)]:
		get_window().size=size_
		for frame in 3:await get_tree().process_frame
		arena.update_camera(1)
		refresh()
		check(get_viewport().get_visible_rect().encloses(card.get_rect()),"health card stays in viewport "+str(size_))
		check(arena.hud.header.get_global_rect().end.x<=size_.x,"health HUD fits window "+str(size_))
	arena.phase="menu"
	refresh()
	check(not card.visible,"combat bars are hidden during character selection")
	var old_card=ally.nameplate.card
	arena.remove_actor(2)
	for frame in 2:await get_tree().process_frame
	check(not is_instance_valid(old_card),"removing an actor also frees its projected health card")
	print("Health bars 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
