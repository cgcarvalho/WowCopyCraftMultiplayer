extends Node

var failures=0
var arena

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func frames() -> void:
	for index in 4:await get_tree().process_frame

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena);arena.set_physics_process(false)
	await frames()
	arena.hud.talent_button.pressed.emit()
	var panel=arena.hud.talent_panel
	check(panel.visible and panel.node_buttons.size()==6,"normal menu button opens a real six-node talent tree")
	panel.node_buttons[5].pressed.emit()
	check(panel.choices[2]==1,"clicking a capstone changes the selected ultimate")
	var apply=panel.content.find_child("ApplyBuild",true,false)
	apply.pressed.emit()
	check(not panel.visible and arena.selected_builds.Tiagolas.choices[2]==1,"Apply commits chosen talents and closes the modal")
	arena.hud.menu_box.find_child("SoloButton",true,false).pressed.emit()
	await frames()
	check(arena.actors[1].build.spec=="duelist" and arena.actors[1].skill_ids()[3]=="duel_blades","solo entry uses the actual selected specialization and replacement ultimate")
	panel.open()
	check(not panel.visible,"combat cannot open the respec interface")
	arena.disconnect_game()
	arena.hud.menu_box.find_child("HostButton",true,false).pressed.emit()
	await frames()
	arena.hud.root.find_child("LobbyHero_Aurora",true,false).pressed.emit()
	check(arena.actors[1].build.spec=="affliction","switching to an unconfigured hero in the lobby initializes its specialization")
	arena.hud.root.find_child("LobbyHero_Tiagolas",true,false).pressed.emit()
	check(arena.actors[1].skill_ids()[3]=="duel_blades","switching back in the lobby preserves the hero's previous talent choices")
	arena.disconnect_game()
	for dimensions in [Vector2i(1280,720),Vector2i(800,600),Vector2i(960,540)]:
		get_window().size=dimensions;await frames()
		for spec in TalentTree3D.TREES:
			var hero=TalentTree3D.TREES[spec].hero
			arena.select_hero(hero)
			arena.select_build({"spec":spec,"choices":[0,1,0]})
			await frames()
			check(get_viewport().get_visible_rect().encloses(arena.hud.menu.get_global_rect()),spec+" selection menu fits "+str(dimensions))
			panel.open();await frames()
			check(panel.chosen_spec==spec and panel.choices==[0,1,0],spec+" reopens its saved choices")
			var fits=get_viewport().get_visible_rect().encloses(panel.panel.get_global_rect())
			for button in panel.node_buttons:fits=fits and panel.panel.get_global_rect().encloses(button.get_global_rect())
			fits=fits and get_viewport().get_visible_rect().encloses(panel.content.find_child("ApplyBuild",true,false).get_global_rect())
			check(fits,spec+" talent choices and Apply fit "+str(dimensions))
			for alternate in 2:
				for id in TalentTree3D.skills({"spec":spec,"choices":[0,0,alternate]}):
					check(preload("res://Scripts/3D/SkillIcons3D.gd").icon(id)!=null,id+" has a real ability icon")
			panel.hide()
	print("Talent UI 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
