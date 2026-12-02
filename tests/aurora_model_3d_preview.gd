extends Node

func _ready() -> void:
	var directory = ProjectSettings.globalize_path("user://aurora-model-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_hero("Aurora")
	arena.select_arena("garden")
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.selection_preview.hide()
	arena.actors[-1].hide()
	var hero = arena.actors[1]
	hero.position = Vector3.ZERO
	hero.visual.rotation.y = PI
	hero.nameplate.hide()
	hero.ring.hide()
	hero.animation_tree.active = false
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 1.65
	arena.camera.position = Vector3(.18,1.02,3)
	arena.camera.look_at(Vector3(0,.61,0))
	for state in [["idle",.35],["run",.14],["strafe_left",.14],["prepare_shadow_bolt",.6],["shadow_bolt",.34],["soul_reap",.4],["death",.85]]:
		hero.animation_player.play(state[0])
		hero.animation_player.seek(state[1],true)
		hero.animation_player.pause()
		await get_tree().create_timer(.15).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join(state[0]+".png"))
	print("AURORA_MODEL_3D_PREVIEW_OK")
	get_tree().quit()
