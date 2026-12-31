extends Node
var arena
var failures = 0
var profile = "user://home-screen-test-%d.cfg" % OS.get_process_id()

func check(value: bool, title: String) -> void:
	if value: print("PASS: "+title)
	else: failures+=1; push_error("FAIL: "+title)

func frames(count: int = 5) -> void:
	for index in count: await get_tree().process_frame

func click(control: Control) -> void:
	var point=control.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new(); motion.position=point; get_viewport().push_input(motion); await frames(1)
	var event=InputEventMouseButton.new(); event.button_index=MOUSE_BUTTON_LEFT; event.position=point; event.pressed=true
	get_viewport().push_input(event)
	event=event.duplicate(); event.pressed=false; get_viewport().push_input(event)
	await frames()

func _ready() -> void:
	get_window().size=Vector2i(1280,720)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; arena.build_library.path=profile+".json"; add_child(arena); arena.set_physics_process(false)
	await frames()
	var home=arena.hud.home
	check(home.solo.has_focus(),"the primary action receives initial keyboard focus")
	check(home.mode_cards.size()==3 and home.hero_badges.size()==8,"home exposes three modes and eight active character badges")
	for id in arena.director.MODES:
		await click(home.mode_cards[id])
		check(arena.director.mode==id and home.mode_cards[id].button_pressed,"mode card selects the real game mode: "+id)
	for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size=dimensions; await frames()
		for hero in HeroCatalog3D.ORDER:
			arena.hud.choose_hero(hero); await frames()
			var screen=get_viewport().get_visible_rect()
			check(screen.encloses(arena.hud.menu.get_global_rect()),hero+" selection panel fits "+str(dimensions))
			var fits=true
			for control in [home.solo,home.host,home.join,home.gallery,home.hero_caption,arena.hud.talent_button,arena.hud.arena_menu,home.find_child("CreateOnline",true,false),home.find_child("JoinOnline",true,false)]: fits=fits and screen.encloses(control.get_global_rect())
			check(fits,"essential actions and hero gallery fit "+hero+" at "+str(dimensions))
			check(home.skills.all(func(button): return button.icon!=null and not button.tooltip_text.is_empty()),"current skills expose artwork and descriptions: "+hero)
	get_window().size=Vector2i(1280,720); await frames()
	await click(home.find_child("JoinOnline",true,false))
	check(home.online_panel.visible and home.online_code.has_focus(),"online room dialog focuses the code field")
	check(arena.hud.menu.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED,"online modal traps keyboard navigation")
	home.online_code.text="?"; home.online_submit.pressed.emit(); await frames()
	check(not arena.connection_pending and home.online_status.text.contains("seis"),"invalid code reports an error before connecting")
	var online_cancel=InputEventAction.new(); online_cancel.action="ui_cancel"; online_cancel.pressed=true; get_viewport().push_input(online_cancel); await frames()
	check(not home.online_panel.visible and home.find_child("JoinOnline",true,false).has_focus(),"Escape closes online entry and restores focus")
	check(arena.online.normalize_code(" ab-cd 23 ")=="ABCD23" and arena.online.valid_code("ABCD23") and not arena.online.valid_code("ABCD01"),"room input normalizes spacing and rejects ambiguous symbols")
	check(arena.online.valid_url("wss://example.com/relay") and not arena.online.valid_url("ws://example.com/relay") and not arena.online.valid_url("wss://user@example.com/relay"),"public relay connections require TLS without credentials in the URL")
	home.join.grab_focus()
	await click(home.join)
	check(home.join_panel.visible and arena.hud.address.has_focus(),"join dialog focuses the address rather than starting a connection")
	check(arena.hud.menu.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED,"keyboard focus cannot escape to the home behind the join dialog")
	arena.hud.address.text="  "; home.join_submit.pressed.emit(); await frames()
	check(arena.phase=="menu" and not arena.connection_pending and home.join_status.text.contains("Informe"),"an empty IP displays a useful error without leaving the menu")
	var cancel=InputEventAction.new(); cancel.action="ui_cancel"; cancel.pressed=true; get_viewport().push_input(cancel); await frames()
	check(not home.join_panel.visible and home.join.has_focus(),"Escape closes the join dialog and restores a usable focus")
	await click(home.topbar.find_child("HomeSettings",true,false))
	check(arena.hud.adventure.settings.visible and get_viewport().gui_get_focus_owner()!=null,"home options support keyboard focus")
	arena.hud.adventure.toggle_settings(); await frames()
	check(home.topbar.find_child("HomeSettings",true,false).has_focus(),"closing options restores home navigation")
	arena.hud.adventure.open_library(); await frames()
	arena.hud.adventure.name_edit.text="Home test"; arena.hud.adventure.save_slot(); await frames()
	var library_focus=get_viewport().gui_get_focus_owner()
	check(library_focus!=null and arena.hud.adventure.library.is_ancestor_of(library_focus),"saving a build preserves keyboard navigation in the rebuilt dialog")
	arena.hud.adventure.library.hide(); await frames()
	arena.select_hero("Aurora"); await frames(); var previous_skin=arena.skin_for("Aurora"); arena.hud.skin_picker.next.pressed.emit(); await frames()
	check(arena.skin_for("Aurora")!=previous_skin,"new home still changes the actual character skin")
	await click(arena.hud.talent_button)
	check(arena.hud.talent_panel.visible,"the character customization action opens the actual talent tree")
	arena.hud.talent_panel.hide()
	await frames(); await click(home.mode_cards.encounter); await click(home.solo)
	check(arena.camp.active() and not home.visible,"the primary action opens preparation and removes the home overlay")
	arena.disconnect_game(); await frames()
	check(home.visible and home.solo.has_focus(),"leaving combat restores the new home and its primary keyboard action")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	for suffix in [".json",".json.bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(profile+suffix))
	print("Home screen 3D failures: "+str(failures)); get_tree().quit(1 if failures else 0)
