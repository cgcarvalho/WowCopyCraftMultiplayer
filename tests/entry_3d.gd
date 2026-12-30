extends Node
var failures = 0

func check(value: bool, title: String) -> void:
	if value: print("PASS: "+title)
	else: failures+=1; push_error("FAIL: "+title)

func _ready() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	check(path=="res://Scenes/3D/Arena3D.tscn","the game starts directly in its 3D scene")
	check(not ResourceLoader.exists("res://Main.tscn"),"the retired 2D entry scene is absent")
	for singleton in ["MultiplayerManager","DamageNumbers","Constants","CombatFeedback"]:
		check(get_node_or_null("/root/"+singleton)==null,"legacy singleton is not initialized: "+singleton)
	var arena=load(path).instantiate(); add_child(arena); arena.set_physics_process(false)
	for index in 4: await get_tree().process_frame
	check(arena is Node3D and arena.phase=="menu" and arena.hud.home.visible,"direct entry shows the new home screen")
	check(arena.hud.root.find_child("Return2D",true,false)==null,"the front door has no path back to 2D")
	arena.hud.root.find_child("SoloButton",true,false).pressed.emit()
	check(arena.camp.active() and arena.actors.has(1),"normal solo action opens the playable 3D camp")
	arena.disconnect_game()
	for index in 3: await get_tree().process_frame
	check(arena.phase=="menu" and arena.hud.home.visible,"leaving a session returns to the 3D home")
	print("3D entry failures: "+str(failures)); get_tree().quit(1 if failures else 0)
