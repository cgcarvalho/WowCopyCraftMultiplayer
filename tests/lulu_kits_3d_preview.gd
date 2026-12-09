extends Node

var arena
var directory=""
var failures=0
var profile="user://lulu-kits-preview-%d.cfg" % OS.get_process_id()

func advance(hero,seconds: float) -> void:
	for index in ceili(seconds/.025):hero.server_tick(.025)

func capture(file: String) -> void:
	for index in 6:
		for actor in arena.actors.values():actor.update_presentation(.02)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))
	print("CAPTURE: ",file)

func clear_popups() -> void:
	for child in arena.get_children():
		if child is Label3D:child.queue_free()

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	if directory.is_empty():directory=ProjectSettings.globalize_path("user://lulu-kits-preview")
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();arena.skin_profile_path=profile;add_child(arena)
	arena.select_hero("Lulu");arena.select_arena("garden")
	var panel=arena.hud.talent_panel
	for resolution in [Vector2i(1280,720),Vector2i(800,600),Vector2i(960,540)]:
		get_window().size=resolution
		for spec in TalentTree3D.branches("Lulu"):
			arena.select_build({"spec":spec,"choices":[0,0,0]});panel.open()
			await capture(spec+"-talents-"+str(resolution.x))
			var fits=get_viewport().get_visible_rect().encloses(panel.panel.get_global_rect())
			for button in panel.node_buttons+panel.skill_buttons:fits=fits and panel.panel.get_global_rect().encloses(button.get_global_rect())
			if not fits:failures+=1;push_error("Lulu talent panel overflows: "+spec+" "+str(resolution))
			panel.hide()
	get_window().size=Vector2i(1280,720)
	arena.select_build({"spec":"precision","choices":[1,0,0]});arena.start_solo()
	arena.set_physics_process(false);arena.set_process(false);arena.selection_preview.hide()
	var hero=arena.actors[1];hero.position=Vector3.ZERO;hero.target_id=-1
	var boss=arena.actors[-1];boss.max_hp=10000;boss.hp=10000;boss.position=Vector3(0,0,-3)
	arena.camera.position=Vector3(6.5,8.5,10.5);arena.camera.look_at(Vector3(0,.5,0))
	hero.kit.counters.aim=3;hero.kit.aim_time=8;hero.cast("marks_aim",-1);advance(hero,.4)
	await capture("precision-cast")
	advance(hero,1.1)
	await capture("precision-critical")
	clear_popups();hero.set_build({"spec":"pack","choices":[1,1,0]});hero.hp=60
	hero.kit.pet_position=Vector3(.8,0,-1.8);hero.cast("pack_mark",-1)
	hero.kit.counters.bond=5;hero.kit.bond_time=8;hero.cast("pack_recall",1)
	advance(hero,.15)
	await capture("pack-recall")
	clear_popups();hero.set_build({"spec":"pack","choices":[0,0,0]});hero.kit.pet_position=Vector3(.7,0,-2.5)
	hero.cast("pack_mark",-1);hero.cast("pack_hunt",1);advance(hero,.1)
	await capture("pack-hunt")
	clear_popups();hero.set_build({"spec":"pack","choices":[0,0,1]});hero.kit.pet_position=Vector3(.7,0,-2.5)
	arena.spawn_actor(-100,true,Vector3(1.5,0,-3.5),"Tiagolas","gladiator")
	arena.spawn_actor(-101,true,Vector3(-1.5,0,-3.5),"Tiagolas","gladiator")
	hero.cast("pack_pounce",-1);advance(hero,.6)
	await capture("pack-pounce")
	for spec in TalentTree3D.branches("Lulu"):
		for mask in 8:
			hero.set_build({"spec":spec,"choices":[mask&1,(mask>>1)&1,(mask>>2)&1]})
			for id in hero.skill_ids():
				if not hero.animation_player.has_animation(id):failures+=1;push_error("Missing Lulu action: "+id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("LULU_KITS_PREVIEW_OK failures=",failures)
	get_tree().quit(1 if failures else 0)
