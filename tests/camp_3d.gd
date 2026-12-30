extends Node
var arena
var failures=0
var profile="user://camp-test-%d.cfg" % OS.get_process_id()

func check(value: bool, text: String) -> void:
	if value: print("PASS: "+text)
	else: failures+=1; push_error("FAIL: "+text)

func frames(count: int=5) -> void:
	for index in count: await get_tree().process_frame

func click(control: Control) -> void:
	var motion=InputEventMouseMotion.new(); motion.position=control.get_global_rect().get_center(); get_viewport().push_input(motion); await frames(1)
	var event=InputEventMouseButton.new(); event.position=motion.position; event.button_index=MOUSE_BUTTON_LEFT; event.pressed=true; get_viewport().push_input(event)
	event=event.duplicate(); event.pressed=false; get_viewport().push_input(event); await frames()

func _ready() -> void:
	get_window().size=Vector2i(1280,720)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; arena.build_library.path=profile+".json"; add_child(arena); arena.set_physics_process(false); await frames()
	await click(arena.hud.home.solo)
	check(arena.camp.active() and arena.scenery_location=="camp","home solo action opens the actual camp")
	check(arena.actors.size()==2 and arena.actors[-1].enemy_kind=="camp_dummy","camp contains a real player and a safe wooden training dummy")
	check(arena.hud.camp_ui.visible and not arena.hud.home.visible,"camp interface replaces the home overlay")
	check(arena.hud.camp_ui.launch.disabled,"a fresh camp cannot depart before readiness")
	for dimensions in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,540),Vector2i(800,600)]:
		get_window().size=dimensions; await frames()
		for hero in HeroCatalog3D.ORDER:
			arena.hud.choose_hero(hero); await frames()
			var screen=get_viewport().get_visible_rect(); var ui=arena.hud.camp_ui
			check(screen.encloses(ui.side.get_global_rect()) and screen.encloses(ui.top.get_global_rect()),"camp roster and primary controls fit "+hero+" at "+str(dimensions))
			check(screen.encloses(ui.ready_button.get_global_rect()) and screen.encloses(ui.launch.get_global_rect()),"ready and departure remain accessible at "+str(dimensions))
			if SkinCatalog3D.choices(hero).size()>1: check(arena.hud.lobby_skin_picker.is_visible_in_tree() and screen.encloses(arena.hud.lobby_skin_picker.get_global_rect()),"cosmetic selection stays visible in camp: "+hero)
	get_window().size=Vector2i(1280,720); arena.hud.choose_hero("Aurora"); await frames()
	var ui=arena.hud.camp_ui; await click(ui.ready_button)
	check(arena.camp.can_launch() and not ui.launch.disabled,"ready uses the GUI path and enables solo departure")
	var skin=arena.skin_for("Aurora"); arena.hud.lobby_skin_picker.next.pressed.emit(); await frames()
	check(arena.skin_for("Aurora")!=skin and not arena.camp.ready.get(1,false),"changing a cosmetic synchronizes the actor and clears readiness")
	arena.request_camp("ready",true); arena.select_build({"spec":"destruction","choices":[0,0,0]})
	check(not arena.camp.ready.get(1,false),"changing talents clears that player's ready flag")
	var old_revision=arena.camp.revision; arena.request_camp("ready",true); arena.request_camp("mode","expedition")
	check(arena.camp.ready.is_empty() and arena.camp.revision>old_revision,"changing the plan invalidates all confirmations")
	check(not arena.camp.command(1,"ready",true,old_revision),"a stale ready packet cannot confirm a newer plan")
	check(not arena.camp.command(999,"ready",true,arena.camp.revision) and not arena.camp.command(1,"ready","yes",arena.camp.revision),"invalid owners and malformed confirmation payloads are rejected")
	arena.actors[1].position=Vector3(0,0,-1.8)
	var interaction=InputEventKey.new(); interaction.physical_keycode=KEY_E; interaction.keycode=KEY_E; interaction.pressed=true; get_viewport().push_input(interaction)
	await frames(); check(ui.plan.is_visible_in_tree() and get_viewport().get_visible_rect().encloses(ui.plan.get_global_rect()),"walking to the expedition table and pressing E opens its actual modal")
	var cancel=InputEventAction.new(); cancel.action="ui_cancel"; cancel.pressed=true; get_viewport().push_input(cancel); await frames(); check(not ui.has_modal(),"Escape closes the expedition table through GUI input")
	arena.request_camp("route","frost"); check(arena.director.route()==["glacier","coliseum","garden","dock"],"winter journey selects a real alternative four-stage route")
	arena.request_camp("training"); var hero=arena.actors[1]; var dummy=arena.actors[-1]
	check(hero.position.distance_to(dummy.position)<2,"training shortcut moves only the requesting actor beside the dummy")
	arena.select_build({"spec":"affliction","choices":[0,0,0]}); arena.command_seen.clear(); arena.request_skill("aff_corruption")
	for index in 10: hero.server_tick(.25)
	check(dummy.hp<dummy.max_hp and not hero.kit.dots.is_empty(),"real periodic skills deal server-owned training damage in camp")
	check(arena.director.metrics.elapsed==0 and arena.rules.hazards.is_empty() and arena.encounter.kind.is_empty(),"camp cannot advance combat metrics or start environmental and boss mechanics")
	check(not arena.hit(dummy,hero,1000),"training dummy cannot hurt a party member")
	arena.hit(hero,dummy,9999999); check(dummy.hp>0,"the camp dummy cannot be killed")
	arena.request_camp("injure"); var injured=hero.hp; arena.request_camp("refill")
	check(injured<hero.max_hp and hero.hp==hero.max_hp and hero.fury==100 and hero.kit.dots.is_empty(),"injury simulation and campfire restoration reset local training state")
	for index in range(2,5): arena.spawn_actor(index,false,arena.camp.spawn(index-1),["","","Charger","Lulu","Gandalfalo"][index],"boss",TalentTree3D.default_build(["","","Charger","Lulu","Gandalfalo"][index]))
	for id in range(1,4): arena.camp.command(id,"ready",true,arena.camp.revision)
	check(not arena.camp.can_launch() and not arena.camp.command(1,"launch",null,arena.camp.revision),"three confirmations cannot launch a four-player group")
	arena.camp.command(4,"ready",true,arena.camp.revision)
	check(arena.camp.can_launch(),"all four preparations enable departure")
	arena.camp.command(1,"launch",null,arena.camp.revision); await frames()
	check(arena.phase=="active" and not arena.camp.enabled and arena.scenery_location=="glacier","departure replaces camp with the selected journey's first arena")
	check(arena.actors[-1].enemy_kind=="boss" and arena.actors[-1].max_hp==2430,"the training dummy becomes the correctly scaled expedition boss")
	check(hero.cooldowns.is_empty() and hero.kit.dots.is_empty() and hero.shield==0,"training costs, effects and defenses cannot carry into the encounter")
	var finished_token=arena.round_id
	arena.finish_round("defeat"); check(arena.camp.enter(),"host can bring the same party back after a result")
	check(arena.accept_command(1,"aff_corruption",-1,finished_token)=="Comando fora da partida","returning to camp rejects commands still in flight from the finished encounter")
	check(arena.actors.size()==5 and arena.camp.ready.is_empty() and arena.director.step==0,"returning preserves party identities and resets journey preparation")
	arena.disconnect_game(); await frames(); check(arena.phase=="menu" and arena.scenery_location==arena.selected_arena and not ui.visible,"leaving the room restores the normal 3D home")
	for suffix in ["",".json",".json.bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(profile+suffix))
	print("Camp 3D failures: "+str(failures)); get_tree().quit(1 if failures else 0)
