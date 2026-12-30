extends Node
var arena
var directory = "res://Art3D/Source/HomeScreen/Validation"
var profile = "user://home-preview-%d.cfg" % OS.get_process_id()
var captures: Array[String] = []

func frames(count: int = 12) -> void:
	for index in count:
		arena.update_camera(1.0/60)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func capture(caption: String) -> void:
	await frames()
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(directory)+"/"+caption+".png")
	captures.append(caption+".png")
	print("CAPTURE "+caption)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; add_child(arena); arena.set_physics_process(false)
	for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size=dimensions; await frames(20)
		await capture("home-%dx%d" % [dimensions.x,dimensions.y])
	get_window().size=Vector2i(1280,720); await frames()
	arena.hud.choose_hero("Aurora"); await capture("aurora")
	arena.hud.home.open_join(); await capture("join-ip"); arena.hud.home.close_join()
	arena.hud.adventure.toggle_settings(); await capture("options"); arena.hud.adventure.toggle_settings()
	arena.hud.adventure.open_library(); await capture("builds"); arena.hud.adventure.library.hide()
	arena.hud.talent_panel.open(); await capture("talents"); arena.hud.talent_panel.hide()
	arena.hud.home.mode_cards.practice.pressed.emit(); arena.hud.home.solo.pressed.emit(); arena.request_camp("ready",true); arena.request_camp("launch"); await capture("practice")
	arena.disconnect_game(); await capture("returned-home")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	var report=FileAccess.open(ProjectSettings.globalize_path(directory)+"/native.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"captures":captures,"resolutions":[[1280,720],[1920,1080],[960,540],[800,600]]},"\t")); report.close()
	print("Home native preview complete"); get_tree().quit()
