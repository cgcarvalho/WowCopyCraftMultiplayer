extends Node
var arena
var failures=0
var profile="user://relay-ui-%d.cfg" % OS.get_process_id()
var output=""

func check(value: bool, title: String) -> void:
	if value: print("PASS: "+title)
	else: failures+=1; push_error("FAIL: "+title)

func frames(count: int=5) -> void:
	for index in count: await get_tree().process_frame

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+(15000 if arena.online.endpoint().begins_with("ws://127.") else 180000)
	while not predicate.call() and Time.get_ticks_msec()<deadline: await get_tree().process_frame
	check(predicate.call(),"online UI request finishes")

func click(control: Control) -> void:
	var event=InputEventMouseButton.new(); event.button_index=MOUSE_BUTTON_LEFT; event.position=control.get_global_rect().get_center(); event.pressed=true
	get_viewport().push_input(event); event=event.duplicate(); event.pressed=false; get_viewport().push_input(event); await frames()

func capture(name_: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(output)+"/"+name_+".png")

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	get_window().size=Vector2i(1280,720)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; add_child(arena); await frames()
	var home=arena.hud.home
	await capture("home-online")
	await click(home.find_child("JoinOnline",true,false)); home.online_code.text="AAAAAA"; await capture("enter-code")
	await click(home.online_submit); await until(func(): return not arena.connection_pending); await frames()
	check(arena.phase=="menu" and home.online_panel.visible and home.online_status.text.contains("encontrada"),"unknown room reports a useful error and permits another attempt")
	check(not home.online_submit.disabled and home.online_code.editable,"failed online entry restores the code field and submit button")
	home.close_online(); home.open_online(true); home.close_online(); await frames()
	check(not arena.connection_pending and not arena.online.active() and arena.phase=="menu","cancel before welcome releases the pending WebSocket and restores the menu")
	await click(home.find_child("CreateOnline",true,false)); await until(func(): return arena.camp.active()); await frames(20)
	check(arena.online.active() and arena.online.valid_code(arena.online.room_code) and not home.visible,"create online opens the actual camp with a shareable code")
	check(arena.hud.camp_ui.room_button.visible and arena.hud.camp_ui.room_button.text.contains(arena.online.room_code),"camp displays the real room code in its invitation button")
	for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size=dimensions; await frames(15)
		var screen=get_viewport().get_visible_rect()
		check(screen.encloses(arena.hud.camp_ui.top.get_global_rect()) and screen.encloses(arena.hud.camp_ui.room_button.get_global_rect()),"room invitation and camp topbar fit "+str(dimensions))
		await capture("room-%dx%d" % [dimensions.x,dimensions.y])
	arena.disconnect_game(); await frames()
	check(arena.phase=="menu" and home.visible and arena.online.room_code.is_empty() and not arena.online.active(),"leaving online clears the session and restores the home")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("RELAY_UI_PASS" if failures==0 else "RELAY_UI_FAIL"); get_tree().quit(1 if failures else 0)
