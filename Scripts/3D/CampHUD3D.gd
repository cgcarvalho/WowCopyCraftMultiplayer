extends Control
const ThemeFactory=preload("res://Scripts/3D/HomeTheme3D.gd")
const Icons=preload("res://Scripts/3D/SkillIcons3D.gd")
var hud
var arena
var top: HBoxContainer
var title: Label
var side: PanelContainer
var box: VBoxContainer
var roster: VBoxContainer
var hero_title: Label
var ready_button: Button
var launch: Button
var counts: Label
var resource: Label
var hint: Label
var plan: PanelContainer
var scrim: ColorRect
var plan_modes: Dictionary={}
var plan_arena: OptionButton
var plan_route: OptionButton
var itinerary: Label
var previous_focus: Control
var was_active=false
var roster_signature: Array=[]
var world_names: Dictionary={}
var layout_signature: Array=[]
var room_button: Button

func label(value: String, font: int=14, color: Color=Color("e6e8e2")) -> Label:
	var result=Label.new(); result.text=value; result.add_theme_font_size_override("font_size",font); result.add_theme_color_override("font_color",color); result.mouse_filter=Control.MOUSE_FILTER_IGNORE; return result

func button(value: String, callback: Callable) -> Button:
	var result=Button.new(); result.text=value; result.pressed.connect(callback); result.focus_mode=Control.FOCUS_ALL; return result

func _ready() -> void:
	arena=hud.arena; name="CampHUD"; theme=ThemeFactory.create()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter=Control.MOUSE_FILTER_IGNORE
	top=HBoxContainer.new(); top.add_theme_constant_override("separation",6); add_child(top)
	title=label("REFÚGIO DA ÚLTIMA CHAMA",22,Color("edcf95")); title.add_theme_font_override("font",ThemeFactory.heading()); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; top.add_child(title)
	room_button=button("",func(): DisplayServer.clipboard_set(arena.online.room_code); arena.message("Código da sala copiado.")); room_button.name="CopyRoomCode"; room_button.tooltip_text="Copiar o código para convidar seus amigos"; room_button.hide(); top.add_child(room_button)
	for data in [["Talentos",func(): hud.talent_panel.open()],["Builds",func(): hud.adventure.open_library()],["Percurso",open_plan],["Opções",func(): hud.adventure.toggle_settings()],["Sair",func(): arena.disconnect_game()]]:
		var action=button(data[0],data[1]); action.name="Camp"+data[0]; top.add_child(action)
	side=PanelContainer.new(); add_child(side); box=VBoxContainer.new(); box.add_theme_constant_override("separation",6); side.add_child(box)
	counts=label("",13,Color("d9c39d")); box.add_child(counts)
	roster=VBoxContainer.new(); roster.add_theme_constant_override("separation",3); box.add_child(roster)
	var hero_row=HBoxContainer.new(); box.add_child(hero_row)
	hero_row.add_child(button("‹",func(): hud.cycle_hero(-1)))
	hero_title=label("",17); hero_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; hero_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; hero_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; hero_row.add_child(hero_title)
	hero_row.add_child(button("›",func(): hud.cycle_hero(1)))
	ready_button=button("ESTOU PRONTO",func(): arena.request_camp("ready",not arena.camp.ready.get(arena.multiplayer.get_unique_id(),false))); ready_button.name="CampReady"; box.add_child(ready_button)
	launch=button("PARTIR",func(): arena.request_camp("launch")); launch.name="CampLaunch"; launch.theme_type_variation="PrimaryAction"; box.add_child(launch)
	resource=label("",12,Color("c6d9d9")); add_child(resource)
	hint=label("",13,Color("f6dbab")); hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; add_child(hint)
	build_plan(); resized.connect(layout); hide()

func build_plan() -> void:
	scrim=ColorRect.new(); scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scrim.color=Color(0,0,0,.6); scrim.z_index=30; scrim.hide(); add_child(scrim)
	plan=PanelContainer.new(); plan.name="CampPlan"; plan.z_index=31; plan.hide(); add_child(plan)
	var column=VBoxContainer.new(); column.add_theme_constant_override("separation",10); plan.add_child(column)
	column.add_child(label("MESA DE EXPEDIÇÃO",23,Color("edcf95")))
	var info=label("O anfitrião escolhe. Alterar o plano desmarca todos os prontos.",13); info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; column.add_child(info)
	var modes=HBoxContainer.new(); modes.add_theme_constant_override("separation",6); column.add_child(modes)
	for id in arena.director.MODES:
		var action=button({"encounter":"Arena","expedition":"Expedição","practice":"Treino"}[id],func(): arena.request_camp("mode",id))
		action.toggle_mode=true; action.size_flags_horizontal=Control.SIZE_EXPAND_FILL; modes.add_child(action); plan_modes[id]=action
	plan_arena=OptionButton.new(); plan_arena.name="CampArena"
	for id in ArenaCatalog3D.IDS: plan_arena.add_item(ArenaCatalog3D.definition(id).name)
	plan_arena.item_selected.connect(func(index): arena.request_camp("arena",ArenaCatalog3D.IDS[index])); column.add_child(plan_arena)
	plan_route=OptionButton.new(); plan_route.name="CampRoute"
	for id in arena.director.ROUTES: plan_route.add_item(arena.director.ROUTES[id].name)
	plan_route.item_selected.connect(func(index): arena.request_camp("route",arena.director.ROUTES.keys()[index])); column.add_child(plan_route)
	itinerary=label("",14,Color("bacdd1")); itinerary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; column.add_child(itinerary)
	var actions=HBoxContainer.new(); actions.add_theme_constant_override("separation",6); column.add_child(actions)
	for data in [["Ir treinar",func(): close_plan(); arena.request_camp("training")],["Restaurar",func(): arena.request_camp("refill")],["Simular ferimentos",func(): arena.request_camp("injure")]]:
		var action=button(data[0],data[1]); action.size_flags_horizontal=Control.SIZE_EXPAND_FILL; actions.add_child(action)
	column.add_child(button("Voltar • Esc",close_plan))

func has_modal() -> bool: return plan!=null and plan.visible

func open_plan() -> void:
	if not arena.camp.active(): return
	arena.local_attacking=false
	previous_focus=get_viewport().gui_get_focus_owner(); plan.show(); scrim.show(); layout(); focus_plan.call_deferred()

func focus_plan() -> void:
	var controls: Array[Control]=[]
	for child in plan.find_children("*","Control",true,false):
		if child is BaseButton and not child.disabled and child.is_visible_in_tree(): controls.append(child)
	for index in controls.size():
		controls[index].focus_next=controls[(index+1)%controls.size()].get_path()
		controls[index].focus_previous=controls[posmod(index-1,controls.size())].get_path()
	if not controls.is_empty(): controls[0].grab_focus()

func close_plan() -> void:
	plan.hide(); scrim.hide(); set_interactive(true)
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree(): previous_focus.grab_focus.call_deferred()
	else: ready_button.grab_focus.call_deferred()

func interact() -> void:
	var actor=arena.actors.get(arena.multiplayer.get_unique_id())
	if actor==null: return
	match arena.camp.nearest(actor.position):
		"map": open_plan()
		"fire": arena.request_camp("refill"); arena.message("Vida, recurso e recargas restaurados.")
		"wardrobe":
			if hud.lobby_skin_picker.is_visible_in_tree(): hud.lobby_skin_picker.picker.grab_focus(); arena.message("Escolha o visual nas setas ou na lista à esquerda.")
			else: ready_button.grab_focus(); arena.message("Este personagem usa seu visual original. O carrossel mostra os outros heróis.")
		"training": arena.local_target=-1; arena.message("1 / 2 / 3 / R: teste suas skills • botão direito: básicos")
		_: arena.message("Aproxime-se da fogueira, mesa, tenda ou manequim para usar E.")

func set_interactive(enabled: bool) -> void:
	for control in [top,side]:
		control.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED
		control.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED

func restore_focus(control: Control = null) -> void:
	if not visible or not arena.camp.active() or has_modal() or hud.talent_panel.visible or hud.adventure.has_modal(): return
	set_interactive(true)
	if is_instance_valid(control) and is_ancestor_of(control) and control.is_visible_in_tree(): control.grab_focus()
	else: ready_button.grab_focus()

func refresh_roster() -> void:
	var state: Array=[]
	for actor in arena.actors.values():
		if not actor.enemy: state.append([actor.actor_id,actor.hero_id,actor.build,arena.camp.ready.get(actor.actor_id,false)])
	if state==roster_signature: return
	roster_signature=state.duplicate(true)
	for child in roster.get_children(): roster.remove_child(child); child.queue_free()
	for entry in state:
		var row=HBoxContainer.new(); row.add_theme_constant_override("separation",6); roster.add_child(row)
		var icon=TextureRect.new(); icon.texture=Icons.specialization(entry[2].get("spec",TalentTree3D.branches(entry[1])[0])); icon.custom_minimum_size=Vector2(22,22); icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; row.add_child(icon)
		var name_=HeroCatalog3D.HEROES[entry[1]].name+(" · você" if entry[0]==arena.multiplayer.get_unique_id() else "")
		var caption=label(("✓ " if entry[3] else "○ ")+name_,13,Color("b8e4c4") if entry[3] else Color("b7c6cb"))
		caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.tooltip_text=HeroCatalog3D.HEROES[entry[1]].name+" · "+TalentTree3D.title(entry[2])+ (" · pronto" if entry[3] else " · preparando"); caption.mouse_filter=Control.MOUSE_FILTER_PASS; row.add_child(caption)

func layout() -> void:
	if top==null: return
	var signature=[size,side.get_combined_minimum_size(),plan.get_combined_minimum_size(),plan.visible]
	if signature==layout_signature: return
	layout_signature=signature
	var compact=size.x<1100 or size.y<650
	var margin=16 if compact else 24
	top.position=Vector2(margin,14); top.size=Vector2(size.x-margin*2,38 if compact else 48)
	title.text="ÚLTIMA CHAMA" if compact else "REFÚGIO DA ÚLTIMA CHAMA"
	title.add_theme_font_size_override("font_size",17 if compact else 22)
	for action in top.get_children():
		if action is Button: action.add_theme_font_size_override("font_size",12 if compact else 14)
	side.position=Vector2(margin,64 if compact else 80); side.size=Vector2(230 if compact else 278,side.get_combined_minimum_size().y)
	resource.position=Vector2(side.position.x,side.get_rect().end.y+6); resource.size=Vector2(side.size.x,20)
	hint.position=Vector2(side.get_rect().end.x+12,top.get_rect().end.y+6); hint.size=Vector2(maxf(100,size.x-hint.position.x-margin),44); hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	plan.size=Vector2(minf(550,size.x-36),plan.get_combined_minimum_size().y); plan.position=((size-plan.size)*.5).round()

func _process(_delta: float) -> void:
	var active=arena.camp.active()
	if active!=was_active:
		was_active=active; visible=active
		if active:
			hud.adventure.settings.hide(); hud.adventure.report_panel.hide(); hud.adventure.library.hide(); hud.talent_panel.hide()
			set_interactive(true)
			hud.lobby_skin_picker.reparent(box); box.move_child(hud.lobby_skin_picker,3)
			hud.lobby_skin_picker.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			hud.lobby_skin_picker.picker.fit_to_longest_item=false; hud.lobby_skin_picker.picker.clip_text=true; hud.lobby_skin_picker.picker.custom_minimum_size.x=90
			hud.lobby_skin_picker.picker.add_theme_font_size_override("font_size",12)
			ready_button.grab_focus.call_deferred()
		else:
			plan.hide(); scrim.hide(); hud.lobby_skin_picker.reparent(hud.root)
			hud.lobby_skin_picker.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			hud.lobby_skin_picker.offset_left=24; hud.lobby_skin_picker.offset_top=246; hud.lobby_skin_picker.offset_right=540; hud.lobby_skin_picker.offset_bottom=292
			hud.static_signature.clear()
	for id in world_names.keys():
		if not is_instance_valid(world_names[id]): world_names.erase(id)
		else: world_names[id].visible=active
	if not active: return
	room_button.visible=arena.online.active() and not arena.online.room_code.is_empty()
	room_button.text="Sala "+arena.online.room_code
	if DisplayServer.get_name()!="headless":
		for actor in arena.actors.values():
			if actor.enemy: continue
			if not world_names.has(actor.actor_id):
				var name_=Label3D.new(); name_.position.y=HeroCatalog3D.model_height(actor.hero_id)+.3
				name_.billboard=BaseMaterial3D.BILLBOARD_ENABLED; name_.font_size=36; name_.pixel_size=.006; name_.outline_size=8; actor.add_child(name_); world_names[actor.actor_id]=name_
			var name_: Label3D=world_names[actor.actor_id]; var confirmed: bool=arena.camp.ready.get(actor.actor_id,false)
			name_.text=("✓ " if confirmed else "")+HeroCatalog3D.HEROES[actor.hero_id].name; name_.modulate=Color("abe2bd") if confirmed else Color("ebe5d0")
	refresh_roster()
	var own=arena.multiplayer.get_unique_id(); var player=arena.actors.get(own)
	var ready: bool=arena.camp.ready.get(own,false)
	if ready: arena.local_attacking=false
	counts.text=("SOLO" if arena.training else "GRUPO · %d / 4" % roster_signature.size())+" · %d prontos" % arena.camp.ready_count()
	hero_title.text=HeroCatalog3D.HEROES[arena.selected_hero].name
	ready_button.text="PRONTO ✓ · desmarcar" if ready else "ESTOU PRONTO"
	launch.disabled=not arena.multiplayer.is_server() or not arena.camp.can_launch()
	launch.text=("PARTIR · "+{"encounter":"ARENA","expedition":"EXPEDIÇÃO","practice":"TREINO"}[arena.director.mode]) if arena.multiplayer.is_server() else "O ANFITRIÃO INICIA"
	launch.tooltip_text="Todos precisam confirmar Estou pronto. Alterar build, visual ou plano exige confirmar novamente."
	resource.text="" if player==null else "%d / %d PV · %s %d" % [player.hp,player.max_hp,HeroCatalog3D.HEROES[player.hero_id].resource,player.fury]
	var nearest="" if player==null else arena.camp.nearest(player.position)
	hint.text=("E · "+{"map":"Escolher percurso","wardrobe":"Escolher visual","fire":"Restaurar vida e recursos","training":"Treinar skills"}.get(nearest,"")) if not nearest.is_empty() else "WASD explorar · E nas estações · 1 / 2 / 3 / R skills"
	if arena.status_time>0 and not arena.status_message.begins_with("Acampamento"): hint.text=arena.status_message
	var modal=hud.talent_panel.visible or hud.adventure.has_modal()
	set_interactive(not modal and not has_modal())
	for id in plan_modes: plan_modes[id].disabled=not arena.multiplayer.is_server(); plan_modes[id].set_pressed_no_signal(arena.director.mode==id)
	plan_arena.visible=arena.director.mode!="expedition"; plan_arena.disabled=not arena.multiplayer.is_server(); plan_arena.select(ArenaCatalog3D.IDS.find(arena.selected_arena))
	plan_route.visible=arena.director.mode=="expedition"; plan_route.disabled=not arena.multiplayer.is_server(); plan_route.select(arena.director.ROUTES.keys().find(arena.director.route_id))
	if arena.director.mode=="expedition":
		var names: Array=[]
		for id in arena.director.route(): names.append(ArenaCatalog3D.definition(id).name)
		itinerary.text=" → ".join(names)+"\nTrês bosses, um evento e bênçãos entre os trechos."
	else: itinerary.text=ArenaCatalog3D.definition(arena.selected_arena).description if arena.director.mode=="encounter" else "Alvo imóvel, sem perigos. Você também pode experimentar suas skills no manequim deste acampamento."
	layout()
