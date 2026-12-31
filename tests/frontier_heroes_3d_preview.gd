extends Node
var arena
var directory="res://Art3D/Source/FrontierHeroes/Validation"
var profile="user://frontier-preview-%d.cfg" % OS.get_process_id()

func frames(count: int = 16) -> void:
	for index in count:
		arena.update_camera(1.0/60);await get_tree().process_frame
	await RenderingServer.frame_post_draw

func capture(name_: String) -> void:
	await frames()
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(directory)+"/"+name_+".png")
	print("CAPTURE "+name_)

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();arena.skin_profile_path=profile;arena.build_library.path=profile+".json";add_child(arena);arena.set_physics_process(false)
	for dimensions in [Vector2i(1280,720),Vector2i(800,600)]:
		get_window().size=dimensions;await frames()
		for hero in ["Samira","Rafaelton"]:
			arena.select_hero(hero);await capture(hero.to_lower()+"-%dx%d" % [dimensions.x,dimensions.y])
	get_window().size=Vector2i(1280,720);await frames()
	for hero in ["Samira","Rafaelton"]:
		arena.select_hero(hero);await frames()
		var player=arena.selection_preview.find_children("*","AnimationPlayer",true,false)[0]
		for clip in (["run","shield_wall","incursion"] if hero=="Samira" else ["run","lute_note","solo"]):
			player.play(clip);player.seek(.30,true);player.pause();await capture(hero.to_lower()+"-"+clip+"-pose")
	for spec in ["raider","jarl","virtuoso","maestro"]:
		arena.select_hero(TalentTree3D.TREES[spec].hero);arena.select_build({"spec":spec,"choices":[0,0,0]})
		arena.hud.talent_panel.open();await capture(spec+"-talents");arena.hud.talent_panel.hide()
		arena.start_solo();arena.set_physics_process(false);arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999
		var hero=arena.actors[1];var boss=arena.actors[-1];hero.position=Vector3(0,0,1);boss.position=Vector3(0,0,-1)
		hero.fury=100;hero.target_id=-1
		if spec=="virtuoso":hero.kit.remember("virt_crescendo",-1,42,6)
		var id=hero.skill_ids()[3];hero.cast(id,1 if hero.ability(id).mode=="SELF" else -1,boss.position)
		for index in 45:hero.server_tick(1.0/30);await get_tree().process_frame
		await capture(spec+"-combat");arena.disconnect_game();await frames()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile));DirAccess.remove_absolute(ProjectSettings.globalize_path(profile+".json"))
	print("FRONTIER_PREVIEW_OK");get_tree().quit()
