extends Node

# Deterministic native-renderer demo. Damage, resources and spells use the
# production combat clock; the seed only makes the recorded crit sequence repeat.
var arena
var elapsed = 0.0
var events = {}
var directory = ""

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://gandalfalo-showcase")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_arena("glacier")
	arena.select_hero("Gandalfalo")
	arena.start_solo()
	arena.local_target = -1
	arena.local_attacking = true
	arena.actors[1].kit.critical_rng.seed = 42

func once(key: String, at: float) -> bool:
	if elapsed < at or events.has(key):return false
	events[key] = true
	return true

func _process(delta: float) -> void:
	if arena == null:return
	elapsed += delta
	var hero = arena.actors.get(1)
	if hero == null:return
	if once("armor", 0.5):arena.request_skill("glacial_armor")
	if once("lance", 1.1):arena.request_skill("frost_lance")
	if once("blizzard", 2.8):arena.send_skill("blizzard", -1, arena.actors[-1].position)
	if elapsed > 5.3 and hero.kit.crystals >= 2 and once("shatter", 5.3):
		arena.request_skill("ice_shatter")
	if once("lance_again", 6.5):arena.request_skill("frost_lance")
	if once("capture", 7.8):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join("combat-preview.png"))
	if once("move", 8.0):Input.action_press("move_left")
	if once("stop", 8.5):Input.action_release("move_left")
	if once("finish", 10):
		print("GANDALFALO_SHOWCASE_OK critical_hits=", hero.kit.critical_hits, " shatter=", events.has("shatter"))
		get_tree().quit()
