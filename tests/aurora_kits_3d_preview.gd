extends Node

var arena
var directory=""
var failures=0

func frames(count: int = 4) -> void:
	for index in count:await get_tree().process_frame

func capture(label: String) -> void:
	await frames();await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(label+".png"))

func advance(hero,seconds: float) -> void:
	for index in ceili(seconds/.025):hero.server_tick(.025)

func _ready() -> void:
	directory=ProjectSettings.globalize_path("user://aurora-kits-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	arena.select_arena("garden");arena.set_physics_process(false)
	for dimensions in [Vector2i(1280,720),Vector2i(800,600),Vector2i(960,540)]:
		get_window().size=dimensions;await frames()
		for spec in ["affliction","destruction"]:
			arena.select_hero("Aurora");arena.select_build({"spec":spec,"choices":TalentTree3D.default_choices(spec)})
			var panel=arena.hud.talent_panel;panel.open();await frames()
			var fits=get_viewport().get_visible_rect().encloses(panel.panel.get_global_rect())
			for button in panel.node_buttons+panel.skill_buttons:fits=fits and panel.panel.get_global_rect().encloses(button.get_global_rect())
			if not fits:failures+=1;push_error("Aurora layout overflow "+spec+" "+str(dimensions))
			await capture(spec+"-"+str(dimensions.x))
			panel.node_buttons[2 if spec=="affliction" else 5].grab_focus()
			await capture(spec+"-tooltip-"+str(dimensions.x));panel.hide()
	get_window().size=Vector2i(1280,720)
	for spec in ["affliction","destruction"]:
		arena.disconnect_game();arena.select_hero("Aurora")
		arena.select_build({"spec":spec,"choices":TalentTree3D.default_choices(spec)});arena.start_solo()
		arena.set_process(false);arena.selection_preview.hide()
		var hero=arena.actors[1];var boss=arena.actors[-1]
		hero.position=Vector3(-1,0,1);hero.target_id=-1;hero.fury=100
		boss.position=Vector3(0,0,-1);boss.max_hp=10000;boss.hp=10000
		arena.camera.position=Vector3(0,8,8);arena.camera.look_at(Vector3(0,.5,0))
		if spec=="affliction":
			hero.kit.proc_chance=1;hero.cast("aff_corruption",-1);hero.cast("aff_agony",-1);advance(hero,3)
			hero.cast("aff_epidemic",1);advance(hero,1.05)
			await capture("affliction-proc")
			hero.cast("aff_haunt",-1);await capture("haunt")
		else:
			hero.cast("dest_veil",1);hero.cast("dest_cataclysm",-1,boss.position);advance(hero,1.55)
			await capture("destruction-ruin")
			hero.cast("dest_chaos",-1);advance(hero,.625);await capture("chaos-sphere")
	print("AURORA_PREVIEW_OK failures=",failures)
	get_tree().quit(1 if failures else 0)
