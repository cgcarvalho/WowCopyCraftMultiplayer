extends Node
var arena
var directory="res://Art3D/Source/Camp/Validation"
var profile="user://camp-preview-%d.cfg" % OS.get_process_id()
var captures: Array[String]=[]

func frames(count: int=16) -> void:
	for index in count:
		arena.update_camera(1.0/60); await get_tree().process_frame
	await RenderingServer.frame_post_draw

func capture(caption: String) -> void:
	var motion=InputEventMouseMotion.new(); motion.position=Vector2(3,3); get_viewport().push_input(motion)
	await frames(); get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(directory)+"/"+caption+".png"); captures.append(caption+".png"); print("CAPTURE "+caption)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)); get_window().size=Vector2i(1280,720)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; add_child(arena); arena.start_camp_solo(); arena.set_physics_process(false)
	arena.training=false # Stage four characters for visual review; network tests use four real processes.
	for index in range(2,5):
		var hero=["","","Aurora","Charger","Gandalfalo"][index]
		arena.spawn_actor(index,false,arena.camp.spawn(index-1),hero,"boss",TalentTree3D.default_build(hero)).set_facing(PI,true)
	for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size=dimensions; await frames(30); await capture("camp-%dx%d" % [dimensions.x,dimensions.y])
	get_window().size=Vector2i(1280,720); arena.director.select_mode("expedition"); arena.director.select_route("frost"); arena.hud.camp_ui.open_plan(); await capture("expedition-table"); arena.hud.camp_ui.close_plan()
	for quality in ["low","balanced","high"]:
		arena.set_graphics_quality(quality,false); await capture("camp-"+quality)
	arena.hud.choose_hero("Aurora"); await frames(); arena.hud.talent_panel.open(); await capture("talents"); arena.hud.talent_panel.hide()
	arena.request_camp("training"); arena.command_seen.clear(); arena.request_skill("aff_corruption"); arena.actors[1].server_tick(.5); await capture("training")
	for id in range(1,5): arena.camp.command(id,"ready",true,arena.camp.revision)
	await capture("party-ready")
	arena.request_camp("launch"); await capture("departed-glacier")
	arena.finish_round("defeat"); arena.camp.enter(); await capture("returned-camp")
	var file=FileAccess.open(ProjectSettings.globalize_path(directory)+"/native.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"captures":captures},"\t")); file.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile)); print("Camp native preview complete"); get_tree().quit()
