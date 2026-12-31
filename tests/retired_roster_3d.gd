extends Node
var arena
var failures=0
var profile="user://roster-retirement-%d.cfg" % OS.get_process_id()

func check(value: bool, title: String) -> void:
	if value: print("PASS: "+title)
	else: failures+=1; push_error("FAIL: "+title)

func frames() -> void:
	for index in 5: await get_tree().process_frame

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; arena.build_library.path=profile+".json"; add_child(arena)
	await frames()
	check(HeroCatalog3D.ORDER.size()==6 and not HeroCatalog3D.is_playable("Tiagolas"),"retired character is absent from the active roster")
	check(arena.selected_hero=="SirGura" and arena.hud.home.hero_badges.size()==6,"the game starts on an active character with six portraits")
	check(arena.hud.home.find_child("HeroBadge_Tiagolas",true,false)==null,"home has no retired portrait")
	var visited=[]
	for index in HeroCatalog3D.ORDER.size():
		arena.hud.cycle_hero(1); visited.append(arena.selected_hero)
	check(not "Tiagolas" in visited and visited.size()==6,"carousel visits only the six active characters")
	var selected=arena.selected_hero; arena.select_hero("Tiagolas")
	check(arena.selected_hero==selected,"a retired ID cannot be selected programmatically through the public action")
	check(not arena.select_build({"spec":"duelist","choices":[0,0,0]}),"retired specialization cannot be applied to an active hero")
	arena.start_camp_solo(); await frames()
	check(HeroCatalog3D.is_playable(arena.actors[1].hero_id),"solo camp spawns an active hero")
	arena.spawn_actor(2,false,arena.camp.spawn(1)); arena.pending_hero[2]=true
	check(arena.apply_hero(2,"Tiagolas",{"spec":"duelist","choices":[0,0,0]},"original"),"first connection from an old build migrates instead of blocking camp preparation")
	check(arena.actors[2].hero_id==HeroCatalog3D.DEFAULT_HERO and arena.actors[2].build.spec=="berserker" and not arena.pending_hero.has(2),"old client receives the replacement hero and its own specialization")
	check(not arena.apply_hero(2,"Tiagolas") and arena.actors[2].hero_id==HeroCatalog3D.DEFAULT_HERO,"later network requests cannot revive the retired hero")
	var library=preload("res://Scripts/3D/BuildLibrary3D.gd").new(); library.path=profile+".json"
	var old={"version":1,"slots":{"Tiagolas":[{"name":"Old","build":{"spec":"duelist","choices":[0,0,0]}}],"Aurora":[{"name":"Saved","build":{"spec":"affliction","choices":[0,0,0]}}]}}
	var file=FileAccess.open(library.path,FileAccess.WRITE); file.store_string(JSON.stringify(old)); file.close(); library.load_library()
	check(not library.slots.has("Tiagolas") and library.slots.get("Aurora",[]).size()==1,"loading an old library hides retired builds and retains active ones")
	check(library.save_build("Tiagolas","Old",{"spec":"duelist","choices":[0,0,0]})==ERR_INVALID_PARAMETER,"retired builds cannot be saved again")
	check(not HeroCatalog3D.is_playable("Samira") and not HeroCatalog3D.is_playable("Rafaelton"),"proposals are not presented as playable characters")
	arena.disconnect_game(); await frames()
	check(HeroCatalog3D.is_playable(arena.selected_hero) and arena.hud.home.visible,"disconnect returns to an active character selection")
	for suffix in ["",".json",".json.bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(profile+suffix))
	print("Roster retirement 3D failures: "+str(failures)); get_tree().quit(1 if failures else 0)
