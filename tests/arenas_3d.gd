extends Node

var failures = 0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures+=1
		push_error("FAIL: "+title)

func fresh(id: String) -> void:
	if arena.phase=="active":arena.finish_round("defeat")
	check(arena.select_arena(id),"host selects "+id)
	if arena.actors.is_empty():arena.start_solo()
	else:arena.start_round()
	arena.rules.next_hazard=999

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	await get_tree().physics_frame
	check(ArenaCatalog3D.IDS.size()==6,"six approved 3D arenas are available")
	for id in ArenaCatalog3D.IDS:
		fresh(id)
		check(arena.find_children("Scenery_*","Node3D",false,false).size()==1,"map swap removes the previous scenery: "+id)
		check(not arena.select_arena("forge" if id!="forge" else "ruins"),"active fight locks map selection: "+id)
		var model=load(ArenaCatalog3D.model_path(id)).instantiate()
		var meshes=model.find_children("*","MeshInstance3D",true,false)
		check(not meshes.is_empty() and meshes[0].mesh.get_aabb().size.x>=23,"real Blender environment imports: "+id)
		model.free()
	fresh("ruins")
	var hero=arena.actors[1]
	var boss=arena.actors[-1]
	arena.hit(hero,boss,500)
	check(boss.hp==300 and arena.rules.ward_active(),"rune ward clamps damage at half health")
	check(not arena.hit(hero,boss,20) and boss.hp==300,"protected boss rejects further damage")
	check(arena.rules.interact(999)=="Interação indisponível","unregistered actors cannot interact")
	arena.rules.interact(1)
	check(not arena.rules.conduits[0] and not arena.rules.conduits[1],"interaction validates authoritative distance")
	hero.position=Vector3(-6.8,0,-2)
	arena.rules.interact(1)
	check(arena.rules.conduits[0] and arena.rules.ward_active(),"first conductor is disabled but protection remains")
	hero.position=Vector3(6.8,0,-2)
	arena.rules.interact(1)
	check(not arena.rules.ward_active() and arena.hit(hero,boss,20) and boss.hp==280,"second conductor releases the boss")
	check(not arena.select_arena("unknown"),"unknown arena identifiers are rejected")
	fresh("forge")
	hero=arena.actors[1]
	hero.position=Vector3.ZERO
	arena.rules.add_hazard("steam",Vector3.ZERO,2.2,1.6,2.2,8,0)
	arena.rules.tick(1.5)
	check(hero.hp==hero.max_hp,"steam cannot damage before its warning expires")
	arena.rules.tick(.2)
	check(hero.hp==hero.max_hp-8,"steam first pulse deals eight damage")
	hero.position=Vector3(-6.4,0,4.8)
	arena.rules.interact(1)
	check(arena.rules.hazards.is_empty() and not arena.rules.available(0),"valve immediately suppresses its side and enters cooldown")
	arena.rules.cycle=0
	arena.rules.spawn_hazard()
	check(arena.rules.hazards.is_empty(),"closed pressure circuit prevents the next steam event")
	arena.rules.tick(8.1)
	check(arena.rules.available(0),"valve becomes available after eight seconds")
	fresh("garden")
	hero=arena.actors[1]
	hero.position=Vector3(-4,0,-3)
	arena.rules.spawn_hazard()
	for frame in 20:arena.rules.tick(.1)
	check(hero.hp<hero.max_hp and arena.rules.marks.has(1),"thorns apply damage and a timed moon curse")
	hero.position=Vector3(-7.2,0,3.7)
	var before=hero.hp
	arena.rules.interact(1)
	check(not arena.rules.marks.has(1) and hero.hp==mini(hero.max_hp,before+8),"moon flower cleanses and heals eight health")
	check(not arena.rules.available(0),"moon flowers cannot be spammed")
	fresh("glacier")
	hero=arena.actors[1]
	arena.rules.spawn_hazard()
	var frost=arena.rules.hazards[0]
	check(not arena.rules.contains(frost,Vector3(0,0,-2.39)) and arena.rules.contains(frost,Vector3(0,0,-2.41)),"crystal beam hit geometry matches its 1.2-meter warning")
	hero.position=Vector3(0,0,-3)
	arena.rules.tick(1.7)
	check(hero.hp==hero.max_hp-16,"crystal beam deals one sixteen-damage impact")
	arena.rules.tick(.5)
	check(hero.hp==hero.max_hp-16 and arena.rules.hazards.is_empty(),"beam expires without a second hit")
	fresh("dock")
	hero=arena.actors[1]
	arena.rules.spawn_hazard()
	var initial=arena.rules.hazards[0].point
	hero.position=Vector3(-6.8,0,-3.5)
	arena.rules.interact(1)
	check(arena.rules.hazards[0].redirected and arena.rules.hazards[0].point!=initial,"rod can divert an already warned lightning strike")
	arena.rules.tick(2)
	check(hero.hp==hero.max_hp,"grounded discharge protects players beside the rod")
	var state=arena.rules.pack()
	var saved=state.rods[0]
	arena.rules.rods[0]=0
	arena.rules.unpack(state)
	check(arena.rules.rods[0]==saved,"snapshot restores interaction cooldowns and hazard state")
	check(not arena.apply_remote_arena("ruins",5) or arena.selected_arena=="ruins","valid authoritative map revision can be applied")
	check(not arena.apply_remote_arena("dock",4) and arena.selected_arena=="ruins","old map revisions cannot restore an obsolete scenery")
	fresh("coliseum")
	hero=arena.actors[1]
	boss=arena.actors[-1]
	check(boss.dormant and not boss.alive() and boss.collision_layer==0,"Jefferson is hidden and untargetable during waves")
	check(arena.rules.wave_index==1 and arena.actors.size()==3,"solo Coliseum opens with one gladiator")
	arena.training=false
	arena.hud._process(0)
	check(arena.hud.room_status.text=="ANFITRIÃO • 1 / 4","wave enemies do not inflate the four-player participant count")
	arena.training=true
	var gladiator=arena.actors[-110]
	check(gladiator.enemy_kind=="gladiator" and gladiator.animation_player.has_animation("attack"),"wave enemy uses its own animated bronze construct model")
	gladiator.visual.rotation.y=0
	gladiator.velocity=Vector3(1.7,0,0)
	gladiator.update_presentation(.2)
	check(is_equal_approx(gladiator.animation_tree.get("parameters/GaitRate/scale"),1.7/3.0),"bronze gladiator footwork matches its own movement speed")
	check(arena.local_target==gladiator.actor_id,"wave enemy is selected automatically")
	gladiator.receive_damage(999)
	arena.rules.tick(.1)
	arena.rules.tick(2)
	check(arena.rules.wave_index==2 and arena.actors.values().filter(func(actor):return actor.actor_id<=-100 and actor.alive()).size()==2,"second solo wave contains two gladiators")
	check(arena.snapshot_packet().size()<=1200,"compressed wave snapshots fit the safe ENet datagram budget")
	for actor in arena.actors.values():
		if actor.actor_id<=-100:actor.receive_damage(999)
	arena.rules.tick(.1)
	arena.rules.tick(2)
	check(arena.rules.stage=="boss" and boss.alive() and not boss.dormant,"clearing both waves starts the boss duel")
	var current_serial=arena.last_serial
	arena.last_serial=100
	arena.receive_roster(arena.pack_actors(),arena.phase,arena.round_id,99,arena.encounter.pack(),arena.selected_arena,arena.arena_revision,{"stage":"waves"})
	check(arena.last_serial==100 and arena.rules.stage=="boss","late reliable roster cannot overwrite a newer snapshot")
	arena.last_serial=current_serial
	arena.encounter.begin_cast("channel",boss,hero)
	hero.position=boss.position+Vector3(0,0,1)
	arena.encounter.interrupt(hero)
	check(arena.rules.interrupts==1,"Coliseum interruption challenge records real interrupts")
	arena.finish_round("defeat")
	check(arena.rules.hazards.is_empty() and arena.actors.size()==2,"round end clears dynamic enemies and hazards")
	arena.start_round()
	check(arena.rules.wave_index==1 and arena.rules.interrupts==0,"restart resets wave and challenge state")
	arena.finish_round("defeat")
	check(arena.select_arena("ruins"),"host can change arena between attempts")
	var direction=arena.steer(Vector3(-6,0,-.3),Vector3(-2,0,-.3))
	check(absf(direction.z)>.1 and direction.is_finite(),"enemy steering routes around a blocking side pedestal")
	for size_ in [Vector2i(1280,720),Vector2i(800,600)]:
		get_window().size=size_
		arena.disconnect_game()
		for frame in 4:await get_tree().process_frame
		var viewport=get_viewport().get_visible_rect()
		check(viewport.encloses(arena.hud.menu.get_global_rect()),"hero and arena selection fit viewport "+str(size_)+" menu "+str(arena.hud.menu.get_global_rect()))
		check(arena.hud.arena_menu.item_count==6,"all six arena choices are available in the menu")
	await get_tree().process_frame
	print("Arenas 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
