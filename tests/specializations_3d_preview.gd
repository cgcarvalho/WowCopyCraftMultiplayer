extends Node

var arena
var directory=""
var failures=0
var ui_only=false

func frames(count: int = 4) -> void:
	for index in count:await get_tree().process_frame

func capture(name_: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(name_+".png"))

func _ready() -> void:
	directory=ProjectSettings.globalize_path("user://specializations-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
		if arg=="--ui-only":ui_only=true
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	arena.select_arena("garden");arena.set_physics_process(false)
	for dimensions in [Vector2i(1280,720),Vector2i(800,600),Vector2i(960,540)]:
		get_window().size=dimensions;await frames()
		for spec in TalentTree3D.TREES:
			arena.select_hero(TalentTree3D.TREES[spec].hero)
			var panel=arena.hud.talent_panel;panel.open();panel.chosen_spec=spec;panel.rebuild();await frames()
			var fits=get_viewport().get_visible_rect().encloses(panel.panel.get_global_rect())
			for button in panel.node_buttons:fits=fits and panel.panel.get_global_rect().encloses(button.get_global_rect())
			if not fits:failures+=1;push_error("Talent tree overflow "+spec+" "+str(dimensions)+" panel="+str(panel.panel.get_global_rect()))
			if dimensions.x==1280 or spec in ["pack","storm","guardian"]:await capture(spec+"-"+str(dimensions.x))
			if ui_only and spec in ["pack","storm"]:
				panel.node_buttons[5].grab_focus();await capture(spec+"-tooltip-"+str(dimensions.x))
			if ui_only and spec=="holy":
				panel.select_talent(2,1);panel.skill_buttons[3].grab_focus()
				await capture(spec+"-channel-tooltip-"+str(dimensions.x))
			panel.hide()
	if ui_only:
		print("SPECIALIZATIONS_PREVIEW_OK failures=",failures)
		get_tree().quit(1 if failures else 0);return
	get_window().size=Vector2i(1280,720)
	for spec in ["pack","storm","mechanist","guardian","holy","blood"]:
		arena.disconnect_game();arena.select_hero(TalentTree3D.TREES[spec].hero)
		arena.select_build({"spec":spec,"choices":[0,0,0]});arena.start_solo();arena.set_process(false)
		arena.selection_preview.hide()
		var hero=arena.actors[1];var boss=arena.actors[-1]
		hero.position=Vector3(-1,0,2);hero.target_id=-1;hero.fury=int(hero.kit.data().cap)
		boss.position=Vector3(0,0,-1)
		arena.camera.position=Vector3(0,11,10);arena.camera.look_at(Vector3(0,0.6,0))
		if spec=="pack":
			hero.cast("pack_mark",-1)
			for index in 70:hero.server_tick(.025)
		elif spec=="mechanist":
			hero.cast("mech_turret",-1,Vector3(-1,0,0));hero.cast("mech_beacon",-1,Vector3(-1,0,0))
		elif spec=="storm":hero.cast("storm_tempest",-1,boss.position);hero.server_tick(1.05)
		elif spec=="guardian":hero.cast("guard_block",1)
		elif spec=="holy":hero.hp=50;hero.cast("holy_mend",1);hero.server_tick(.4)
		else:boss.position=Vector3(-1,0,.7);hero.cast("blood_rend",-1);hero.server_tick(.1)
		hero.update_presentation(0)
		await get_tree().create_timer(.3).timeout
		await capture("combat-"+spec)
		if spec=="pack":
			arena.hud.hide();boss.hide();hero.nameplate.hide();hero.ring.hide()
			hero.visual.rotation.y=PI
			arena.camera.projection=Camera3D.PROJECTION_ORTHOGONAL;arena.camera.size=2.6
			arena.camera.position=Vector3(0,2,6);arena.camera.look_at(Vector3(0,.75,1))
			await capture("matilha-closeup");arena.hud.show()
	print("SPECIALIZATIONS_PREVIEW_OK failures=",failures)
	get_tree().quit(1 if failures else 0)
