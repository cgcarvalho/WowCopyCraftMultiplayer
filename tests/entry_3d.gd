extends Node

var failures = 0

func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func frames() -> void:
	for index in 5:
		await get_tree().process_frame

func _ready() -> void:
	await frames()
	# Keep this harness outside current_scene while exercising real scene changes.
	var main = preload("res://Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await frames()
	var original_scale = get_window().content_scale_mode
	var button = main.menu.get_node("Screen/SafeArea/Scroll/Center/Panel/VBoxContainer/Prototype3D")
	check(button is Button, "2D menu exposes playable 3D entry")
	button.pressed.emit()
	await frames()
	var arena = get_tree().current_scene
	check(arena.scene_file_path == "res://Scenes/3D/Arena3D.tscn" and arena.phase == "menu", "entry opens 3D mode selection")
	arena.hud.menu_box.find_child("SoloButton", true, false).pressed.emit()
	await frames()
	check(arena.phase == "active" and arena.actors.size() == 2, "solo button starts playable fight")
	arena.hud.leave_button.pressed.emit()
	await frames()
	check(arena.phase == "menu" and arena.actors.is_empty(), "leave button returns to mode selection")
	arena.hud.menu_box.find_child("Return2D", true, false).pressed.emit()
	await frames()
	check(get_tree().current_scene.scene_file_path == "res://Main.tscn" and get_window().content_scale_mode == original_scale, "return restores 2D menu and its window scaling")
	print("3D entry failures: ", failures)
	get_tree().quit(1 if failures else 0)
