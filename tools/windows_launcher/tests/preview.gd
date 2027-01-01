extends SceneTree

func _initialize() -> void: show_preview.call_deferred()

func show_preview() -> void:
	var screen=preload("res://scripts/Launcher.gd").new();screen.auto_start=false;root.add_child(screen)
	OS.low_processor_usage_mode=false
	screen.version_label.text="Versão instalada: 1.0.0"
	screen.status.text="Atualizando para 1.0.1"
	screen.show_progress(682000000,1099000000)
	screen.play.disabled=false
	for frame in 8:await process_frame
	await RenderingServer.frame_post_draw
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):root.get_texture().get_image().save_png(arg.trim_prefix("--output="))
	screen.background_window()
	for frame in 2:await process_frame
	if root.mode!=Window.MODE_MINIMIZED:printerr("Window did not minimize");quit(1);return
	screen.restore_window()
	for frame in 2:await process_frame
	if root.mode!=Window.MODE_WINDOWED:printerr("Window did not restore");quit(1);return
	print("LAUNCHER_WINDOW_MODES: PASS")
	quit()
