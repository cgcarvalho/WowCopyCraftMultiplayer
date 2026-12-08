extends Node

var arena
var directory=""
var failures=0
var profile="user://charger-kits-preview-%d.cfg" % OS.get_process_id()

func capture(file: String) -> void:
	for index in 4:
		for actor in arena.actors.values():actor.update_presentation(.02)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))
	print("CAPTURE: ",file)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	if directory.is_empty():directory=ProjectSettings.globalize_path("user://charger-kits-preview")
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();arena.skin_profile_path=profile;add_child(arena)
	arena.select_hero("Charger")
	var panel=arena.hud.talent_panel
	for spec in TalentTree3D.branches("Charger"):
		arena.select_build({"spec":spec,"choices":[0,0,0]})
		await capture(spec+"-selection")
		panel.open()
		await capture(spec+"-talents")
		panel.node_buttons[5].pressed.emit()
		panel.skill_buttons[3].grab_focus()
		await capture(spec+"-alternate-r")
		panel.hide()
	for resolution in [Vector2i(800,600),Vector2i(960,540)]:
		get_window().size=resolution
		for spec in TalentTree3D.branches("Charger"):
			arena.select_build({"spec":spec,"choices":[0,1,0]});panel.open()
			await capture(spec+"-talents-"+str(resolution.x))
			var fits=get_viewport().get_visible_rect().encloses(panel.panel.get_global_rect())
			for button in panel.content.find_children("Branch_*","Button",true,false)+panel.node_buttons+panel.skill_buttons:
				fits=fits and panel.panel.get_global_rect().encloses(button.get_global_rect())
			if not fits:failures+=1;push_error("Charger talent interface overflows: "+spec+" "+str(resolution))
			panel.hide()
	get_window().size=Vector2i(1280,720)
	arena.select_build({"spec":"protection","choices":[0,0,0]});arena.start_solo()
	arena.set_physics_process(false);arena.set_process(false)
	arena.selection_preview.hide()
	var hero=arena.actors[1];hero.position=Vector3.ZERO
	var boss=arena.actors[-1];boss.position=Vector3(0,0,-1.6);boss.max_hp=10000;boss.hp=10000
	hero.set_skin("gladiator");hero.fury=5
	hero.cast("prot_ground",-1);hero.cast("prot_aegis",1);hero.cast("prot_throw",-1)
	hero.server_tick(.25);hero.cast("prot_sanctuary",1)
	arena.camera.position=Vector3(7,8,10);arena.camera.look_at(Vector3(0,.6,0))
	await capture("bastion-in-game")
	hero.set_build({"spec":"vengeance","choices":[0,0,1]});hero.set_skin("brewmaster");hero.fury=5
	hero.cast("venge_debt",-1);arena.hit(boss,hero,60);hero.cast("venge_penance",1)
	await capture("vengeance-in-game")
	hero.set_build({"spec":"holy","choices":[0,0,0]});hero.set_skin("noble");hero.hp=30;hero.fury=5
	var ally=arena.spawn_actor(42,false,Vector3(2.5,0,0),"SirGura","boss",TalentTree3D.default_build("SirGura"));ally.hp=40
	hero.cast("holy_beacon",1);hero.cooldowns.clear();hero.cast("holy_beacon",42)
	hero.cast("holy_mend",42);hero.server_tick(.4)
	await capture("light-dual-farol-in-game")
	hero.set_build({"spec":"holy","choices":[0,1,1]});hero.hp=30;hero.fury=5
	hero.cast("holy_communion",1);hero.server_tick(.4)
	await capture("light-communion-in-game")
	for skin in SkinCatalog3D.CHARGER:
		for spec in TalentTree3D.branches("Charger"):
			for capstone in 2:
				hero.set_build({"spec":spec,"choices":[1,1,capstone]});hero.set_skin(skin)
				for id in hero.skill_ids():
					if not hero.animation_player.has_animation(id):failures+=1;push_error("Missing Charger animation: "+skin+" "+id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("CHARGER_KITS_PREVIEW_OK failures=",failures)
	get_tree().quit(1 if failures else 0)
