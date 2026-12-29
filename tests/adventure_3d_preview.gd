extends Node
var arena
var directory = "res://Art3D/Source/AdventureBosses/Validation"
var failures = 0

func frames(count: int = 8) -> void:
	for index in count:
		if arena!=null:
			arena.update_camera(1.0/60)
			for actor in arena.actors.values(): actor.update_presentation(1.0/60)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func capture(name_: String) -> void:
	await frames()
	var image = get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(directory)+"/"+name_+".png")
	print("CAPTURE "+name_)

func check(value: bool, text: String) -> void:
	if value: print("PASS: "+text)
	else: failures+=1; push_error("FAIL: "+text)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): directory = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate(); add_child(arena); arena.set_physics_process(false)
	await frames()
	await capture("selection-1280")
	get_window().size = Vector2i(800,600); await frames(15)
	check(Rect2(Vector2.ZERO,Vector2(800,600)).encloses(arena.hud.menu.get_global_rect()),"new selection controls fit 800x600 without scrolling")
	await capture("selection-800")
	get_window().size = Vector2i(1280,720); await frames(15)
	arena.select_hero("Aurora"); arena.select_build({"spec":"affliction","choices":[0,0,0]}); arena.start_solo(); arena.set_physics_process(false)
	for index in 3:
		var hero = ["SirGura","Charger","Gandalfalo"][index]
		arena.spawn_actor(index+2,false,arena.spawn_point(index+1),hero,"boss",TalentTree3D.default_build(hero))
	var player = arena.actors[1]; player.position = Vector3(-1,0,1); player.kit.buffs.haunt_proc=8; player.kit.counters.torment=6
	arena.director.support.ping(1,Vector3(2,0,-1),arena.round_id)
	await capture("party-and-proc")
	check(arena.hud.adventure.party_buttons.size()==3,"three allied party frames appear in the native renderer")
	check(arena.hud.adventure.meter.highlighted,"instant cast proc has a prominent native HUD cue")
	check(not arena.actors[-1].nameplate.card.visible,"boss health is not duplicated above the boss")
	arena.hud.adventure.toggle_settings(); await capture("settings")
	check(arena.hud.adventure.settings.get_global_rect().end.y<720,"settings remain inside the screen")
	arena.hud.adventure.toggle_settings()
	for map_id in ArenaCatalog3D.IDS:
		arena.finish_round("defeat"); arena.select_arena(map_id); arena.start_round(); arena.hud.adventure.report_panel.hide()
		var boss = arena.actors[-1]; boss.position = Vector3(0,0,-1)
		player = arena.actors[1]; player.position = Vector3(0,0,2.5)
		if map_id=="forge": arena.encounter.begin_cast("hammer",boss,player)
		elif map_id=="dock": arena.encounter.begin_cast("tide",boss,player)
		await capture("arena-"+map_id)
		check(arena.scenery.get_node("DistantLandscape").get_child_count()>10,"distant scenery fills the "+map_id+" background")
		check(arena.scenery.get_node("DistantLandscape").find_children("*","CollisionObject3D",true,false).is_empty(),"backdrop cannot change combat navigation: "+map_id)
	arena.finish_round("defeat"); arena.director.select_mode("expedition"); arena.start_round(); arena.finish_round("victory")
	await frames(); arena.hud.adventure.report_panel.hide(); await capture("expedition-blessings")
	arena.hud.adventure.open_library(); await capture("build-library"); arena.hud.adventure.library.hide()
	arena.director.select_mode("practice"); arena.start_round(); arena.set_physics_process(false)
	player = arena.actors[1]; player.position = Vector3(0,0,2)
	for index in 6:
		arena.director.metrics.skill_context[1]="aff_haunt"; arena.hit(player,arena.actors[-1],18); arena.director.metrics.tick(arena,1)
	arena.director.metrics.skill_context.erase(1)
	await capture("practice")
	arena.finish_round("victory"); await frames(); arena.hud.adventure.open_report(); await capture("combat-report")
	var file = FileAccess.open(ProjectSettings.globalize_path(directory)+"/native.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures":failures,"renderer":"Forward+","resolution":[1280,720],"small_resolution":[800,600]},"\t")); file.close()
	print("Adventure native failures: "+str(failures)); get_tree().quit(1 if failures else 0)
