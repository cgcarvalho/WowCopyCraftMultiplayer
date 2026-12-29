extends CanvasLayer

const Slot = preload("res://Scripts/3D/SkillSlot3D.gd")
const Icons = preload("res://Scripts/3D/SkillIcons3D.gd")
const CastBar = preload("res://Scripts/3D/CastBar3D.gd")

var arena: Node3D
var root: Control
var menu: PanelContainer
var menu_box: VBoxContainer
var address: LineEdit
var status: Label
var player_status: Label
var cast_bar: Control
var boss_status: Label
var player_vitals: Control
var boss_vitals: Control
var room_status: Label
var spell_status: Label
var result: Label
var start_button: Button
var leave_button: Button
var skill_buttons: Array[Button] = []
var interrupt_button: Button
var attack_button: Button
var skill_bar: GridContainer
var header: MarginContainer
var bottom: VBoxContainer
var hero_title: Label
var hero_details: Label
var hero_selector: HBoxContainer
var arena_menu: OptionButton
var arena_lobby: OptionButton
var arena_description: Label
var arena_status: Label
var talent_panel: Control
var talent_button: Button
var lobby_talent_button: Button
var skin_picker: HBoxContainer
var lobby_skin_picker: HBoxContainer
var camera_shake: CheckButton
var static_signature: Array = []
var static_refresh_count = 0
var quality_picker: OptionButton
var adventure: Control
var tips: Label

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme = Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_outline_color","Label",Color("101722"))
	theme.set_constant("outline_size","Label",2)
	for type in ["PanelContainer", "Button", "LineEdit"]:
		var style = StyleBoxFlat.new()
		style.bg_color = Color("16212eed")
		style.border_color = Color("637482")
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 12
		style.content_margin_bottom = 12
		theme.set_stylebox("panel" if type == "PanelContainer" else "normal", type, style)
		if type == "Button":
			var hover = style.duplicate()
			hover.bg_color = Color("344857")
			hover.border_color = Color("ebc58b")
			theme.set_stylebox("hover", type, hover)
			theme.set_stylebox("pressed", type, hover)
			var disabled = style.duplicate()
			disabled.bg_color = Color("17212cdd")
			disabled.border_color = Color("35414a")
			theme.set_stylebox("disabled", type, disabled)
			theme.set_color("font_disabled_color", type, Color("83919c"))
	root.theme = theme
	header = MarginContainer.new()
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 24
	header.offset_right = -24
	header.offset_top = 18
	root.add_child(header)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	header.add_child(row)
	var player_column = VBoxContainer.new()
	row.add_child(player_column)
	player_vitals = preload("res://Scripts/3D/HealthBar3D.gd").new()
	player_column.add_child(player_vitals)
	player_vitals.custom_minimum_size.x = 240
	player_status = label("", 18)
	player_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_status.custom_minimum_size.x = 240
	player_column.add_child(player_status)
	cast_bar = CastBar.new()
	player_column.add_child(cast_bar)
	var center = VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(center)
	boss_vitals = preload("res://Scripts/3D/HealthBar3D.gd").new()
	center.add_child(boss_vitals)
	boss_vitals.custom_minimum_size.x = 200
	boss_status = label("", 19)
	boss_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(boss_status)
	spell_status = label("", 17, Color("ffbd8e"))
	spell_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spell_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(spell_status)
	var right = VBoxContainer.new()
	row.add_child(right)
	room_status = label("", 13)
	right.add_child(room_status)
	leave_button = button("Sair da sala", func(): arena.disconnect_game())
	right.add_child(leave_button)
	camera_shake = CheckButton.new()
	camera_shake.text = "Tremor da câmera"
	camera_shake.tooltip_text = "Tremores discretos nos impactos fortes. Desative para manter a câmera estável."
	camera_shake.button_pressed = arena.camera_rig.shake_enabled
	camera_shake.focus_mode = Control.FOCUS_NONE
	camera_shake.add_theme_font_size_override("font_size", 13)
	camera_shake.toggled.connect(func(enabled: bool): arena.camera_rig.set_shake_enabled(enabled))
	right.add_child(camera_shake)
	quality_picker=OptionButton.new()
	quality_picker.name="GraphicsQuality"
	quality_picker.tooltip_text="Ajusta antialiasing, efeitos de luz e distância de detalhe. Alto preserva a qualidade atual."
	for title in arena.RenderQuality.LABELS:quality_picker.add_item(title)
	quality_picker.select(arena.RenderQuality.IDS.find(arena.RenderQuality.current))
	quality_picker.item_selected.connect(func(index):arena.set_graphics_quality(arena.RenderQuality.IDS[index]))
	right.add_child(quality_picker)
	bottom = VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.offset_top = -232
	bottom.offset_bottom = -16
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 7)
	root.add_child(bottom)
	status = label("", 15, Color("f1d4a6"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(status)
	arena_status = label("",13,Color("b5cddd"))
	arena_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arena_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(arena_status)
	tips = label("WASD mover • Clique/Tab alvo • Dir. ataque • 1/2/3/R habilidades • F interromper • E interagir • Roda zoom", 13)
	tips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(tips)
	skill_bar = GridContainer.new()
	skill_bar.columns = 6
	skill_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skill_bar.add_theme_constant_override("h_separation", 8)
	skill_bar.add_theme_constant_override("v_separation", 6)
	bottom.add_child(skill_bar)
	var keys = ["1", "2", "3", "R"]
	for index in 4:
		var id = Tiagolas3D.SKILLS[index]
		var skill: Dictionary = Tiagolas3D.MOVES[id]
		var slot = index
		var control = Slot.new()
		control.pressed.connect(func():
			var actor = arena.actors.get(arena.multiplayer.get_unique_id())
			if actor:
				arena.request_skill(actor.skill_ids()[slot]))
		control.tooltip_text = skill.description.replace("360 unidades", "3,6 m").replace("150", "1,5 m").replace("180", "1,8 m") + "\nRecarga: %d s • Fúria: %d" % [skill.cd, skill.mana]
		skill_buttons.append(control)
		skill_bar.add_child(control)
		control.bind(id,skill.name,keys[index],Icons.icon(id),Color("e5bb85"))
	attack_button = Slot.new()
	attack_button.pressed.connect(func(): arena.local_attacking = not arena.local_attacking)
	skill_bar.add_child(attack_button)
	interrupt_button = Slot.new()
	interrupt_button.pressed.connect(func(): arena.request_skill("interrupt"))
	skill_bar.add_child(interrupt_button)
	result = label("", 28, Color("f0c98d"))
	result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result.offset_left = -290
	result.offset_right = 290
	result.offset_top = -80
	result.offset_bottom = 40
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(result)
	start_button = button("Começar combate", func(): arena.start_round())
	start_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	start_button.offset_left = -140
	start_button.offset_right = 140
	start_button.offset_top = 50
	start_button.offset_bottom = 100
	root.add_child(start_button)
	build_menu()
	talent_panel=preload("res://Scripts/3D/TalentPanel3D.gd").new()
	talent_panel.arena=arena;root.add_child(talent_panel)
	root.resized.connect(resize_layout)
	adventure = preload("res://Scripts/3D/AdventureHUD3D.gd").new()
	adventure.hud = self
	root.add_child(adventure)
	resize_layout()

func build_menu() -> void:
	menu = PanelContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.offset_left = -280
	menu.offset_right = 280
	menu.offset_top = -265
	menu.offset_bottom = 265
	root.add_child(menu)
	menu.theme = root.theme.duplicate()
	for state in ["normal","hover","pressed","disabled"]:
		var compact = root.theme.get_stylebox(state,"Button").duplicate()
		compact.content_margin_top = 8
		compact.content_margin_bottom = 8
		menu.theme.set_stylebox(state,"Button",compact)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 6)
	menu.add_child(menu_box)
	menu_box.add_child(label("WORLD OF COPYCRAFT / 3D", 14, Color("e8c593")))
	hero_selector = HBoxContainer.new()
	menu_box.add_child(hero_selector)
	hero_selector.add_child(button("‹", func(): cycle_hero(-1)))
	hero_title = label("", 26)
	hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_selector.add_child(hero_title)
	hero_selector.add_child(button("›", func(): cycle_hero(1)))
	skin_picker = preload("res://Scripts/3D/SkinPicker3D.gd").new()
	skin_picker.name = "SkinPicker"
	menu_box.add_child(skin_picker)
	skin_picker.skin_selected.connect(func(id: String): arena.select_skin(id))
	hero_details = label("", 14)
	hero_details.custom_minimum_size = Vector2(0, 92)
	hero_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(hero_details)
	talent_button=button("Especialização e talentos",func():talent_panel.open())
	talent_button.name="TalentButton";menu_box.add_child(talent_button)
	arena_menu = build_arena_picker(menu_box)
	arena_menu.name = "ArenaMenu"
	var play_row = HBoxContainer.new()
	menu_box.add_child(play_row)
	var solo = button("Jogar solo",func():arena.prepare_build();arena.start_solo())
	solo.name = "SoloButton"
	solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_row.add_child(solo)
	var host = button("Criar sala para quatro",func():arena.prepare_build();arena.host_game())
	host.name = "HostButton"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_row.add_child(host)
	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "IP do anfitrião"
	address.max_length = 253
	address.tooltip_text = "Na mesma máquina: 127.0.0.1. Na rede local: IP do anfitrião. UDP 8083."
	menu_box.add_child(address)
	menu_box.add_child(button("Entrar na sala",func():arena.prepare_build();arena.join_game(address.text)))
	var return_button = button("Voltar ao jogo 2D", func(): arena.return_to_2d())
	return_button.name = "Return2D"
	menu_box.add_child(return_button)
	menu_box.add_child(label("%d heróis • %d arenas • WASD + 1/2/3/R • UDP 8083" % [HeroCatalog3D.ORDER.size(), ArenaCatalog3D.IDS.size()], 12, Color("a5b3c0")))
	var lobby_choices = HBoxContainer.new()
	lobby_choices.name = "LobbyChoices"
	lobby_choices.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	lobby_choices.offset_top = 130
	lobby_choices.offset_left = 24
	lobby_choices.offset_right = -24
	root.add_child(lobby_choices)
	for id in HeroCatalog3D.ORDER:
		var option = button(HeroCatalog3D.HEROES[id].name, func(): choose_hero(id))
		option.name = "LobbyHero_" + id
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lobby_choices.add_child(option)
	var map_choices = HBoxContainer.new()
	map_choices.name = "ArenaChoices"
	map_choices.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	map_choices.offset_left = 24
	map_choices.offset_right = -24
	map_choices.offset_top = 190
	root.add_child(map_choices)
	arena_lobby = build_arena_picker(map_choices)
	arena_lobby.name = "ArenaLobby"
	arena_description = label("",13)
	arena_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	arena_description.custom_minimum_size.x = 200
	arena_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_choices.add_child(arena_description)
	lobby_talent_button=button("Talentos",func():talent_panel.open())
	lobby_talent_button.name="LobbyTalents";map_choices.add_child(lobby_talent_button)
	lobby_skin_picker = preload("res://Scripts/3D/SkinPicker3D.gd").new()
	lobby_skin_picker.name = "LobbySkins"
	lobby_skin_picker.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	lobby_skin_picker.offset_left = 24
	lobby_skin_picker.offset_top = 246
	lobby_skin_picker.offset_right = 540
	lobby_skin_picker.offset_bottom = 292
	root.add_child(lobby_skin_picker)
	lobby_skin_picker.skin_selected.connect(func(id: String): arena.select_skin(id))

func build_arena_picker(parent: Control) -> OptionButton:
	var row = HBoxContainer.new()
	parent.add_child(row)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label("ARENA",12,Color("e5c58e")))
	var option = OptionButton.new()
	option.custom_minimum_size.x = 240
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)
	for id in ArenaCatalog3D.IDS:
		option.add_item(ArenaCatalog3D.definition(id).name)
		option.set_item_tooltip(option.item_count-1,ArenaCatalog3D.definition(id).description)
	option.item_selected.connect(func(index): arena.select_arena(ArenaCatalog3D.IDS[index]))
	return option

func cycle_hero(direction: int) -> void:
	var index = HeroCatalog3D.ORDER.find(arena.selected_hero)
	choose_hero(HeroCatalog3D.ORDER[posmod(index + direction, HeroCatalog3D.ORDER.size())])

func choose_hero(id: String) -> void:
	if arena.phase not in ["menu","lobby"]:return
	if arena.selected_builds.get(id,{}).is_empty():
		arena.selected_builds[id]=TalentTree3D.default_build(id)
	arena.select_hero(id)

func resize_layout() -> void:
	var small = root.size.x < 1100
	skill_bar.columns = 3 if root.size.x<760 else 6
	bottom.offset_top = -366 if skill_bar.columns==3 else -232
	player_status.add_theme_font_size_override("font_size", 14 if small else 18)
	boss_status.add_theme_font_size_override("font_size", 14 if small else 19)
	spell_status.add_theme_font_size_override("font_size", 13 if small else 17)
	for control in skill_buttons+[attack_button,interrupt_button]:
		control.set_compact(small)
	player_status.custom_minimum_size.x = 190 if small else 240
	player_vitals.custom_minimum_size.x = 190 if small else 240
	cast_bar.set_compact(small)
	result.add_theme_font_size_override("font_size",22 if small else 28)
	result.offset_top = -45 if small else -80
	result.offset_bottom = 50 if small else 40
	if lobby_skin_picker != null:
		lobby_skin_picker.offset_right = minf(540, root.size.x - 24)

func has_text_focus() -> bool:
	return root.get_viewport().gui_get_focus_owner() is LineEdit or (talent_panel!=null and talent_panel.visible) or (adventure!=null and adventure.has_modal())

func refresh_static() -> void:
	var selected_build: Dictionary = arena.selected_builds.get(arena.selected_hero,{})
	var signature = [arena.phase,arena.multiplayer.is_server(),arena.selected_hero,arena.skin_for(arena.selected_hero),arena.selected_arena,selected_build,root.size,menu.get_combined_minimum_size(),lobby_skin_picker.get_rect()]
	if signature == static_signature:return
	static_signature = signature.duplicate(true)
	static_refresh_count += 1
	if arena.phase=="active" and talent_panel.visible:talent_panel.hide()
	lobby_talent_button.disabled=arena.phase=="active"
	menu.visible = arena.phase == "menu"
	header.visible = not menu.visible
	skill_bar.visible = arena.phase == "active"
	start_button.visible = arena.phase in ["lobby", "victory", "defeat"] and arena.multiplayer.is_server()
	start_button.text = "Começar combate" if arena.phase == "lobby" else "Jogar novamente"
	result.visible = arena.phase in ["lobby", "victory", "defeat"]
	root.get_node("LobbyChoices").visible = arena.phase == "lobby"
	root.get_node("ArenaChoices").visible = arena.phase in ["lobby","victory","defeat"]
	skin_picker.refresh(arena.selected_hero, arena.skin_for(arena.selected_hero), arena.phase == "menu")
	lobby_skin_picker.refresh(arena.selected_hero, arena.skin_for(arena.selected_hero), arena.phase in ["lobby", "victory", "defeat"])
	lobby_skin_picker.visible = lobby_skin_picker.visible and arena.phase in ["lobby", "victory", "defeat"]
	# Leave room below the lobby's outfit row for the result and start button.
	var dressing = lobby_skin_picker.visible
	var compact_result = root.size.x < 1100
	var outfit_bottom = lobby_skin_picker.get_rect().end.y + 12
	var result_top = maxf(0, outfit_bottom - root.size.y * 0.5)
	result.offset_top = result_top if dressing else (-45 if compact_result else -80)
	result.offset_bottom = result_top + (96 if compact_result else 132) if dressing else (50 if compact_result else 40)
	start_button.offset_top = result.offset_bottom + 12 if dressing else 50
	start_button.offset_bottom = start_button.offset_top + 50
	for picker in [arena_menu,arena_lobby]:
		picker.select(ArenaCatalog3D.IDS.find(arena.selected_arena))
		picker.disabled = not arena.multiplayer.is_server() or arena.phase == "active"
	arena_description.text = ArenaCatalog3D.definition(arena.selected_arena).description if arena.multiplayer.is_server() else "Arena definida pelo anfitrião"
	arena_status.visible = arena.phase != "menu"
	var selected: Dictionary = HeroCatalog3D.HEROES[arena.selected_hero]
	if not arena.selected_builds.has(arena.selected_hero):selected_build=TalentTree3D.default_build(arena.selected_hero)
	talent_button.text="Talentos • "+TalentTree3D.title(selected_build)
	hero_title.text = selected.name + "  %d/%d" % [HeroCatalog3D.ORDER.find(arena.selected_hero) + 1, HeroCatalog3D.ORDER.size()]
	var descriptions: Array[String] = []
	for id in (selected.skills if selected_build.is_empty() else TalentTree3D.skills(selected_build)):
		descriptions.append(HeroCatalog3D.ability(id).name)
	hero_details.text = selected.role + "\n" + HeroCatalog3D.passive(arena.selected_hero).summary + "\n\n1 • " + descriptions[0] + "    2 • " + descriptions[1] + "\n3 • " + descriptions[2] + "    R • " + descriptions[3]
	if not selected_build.is_empty():
		var tree=TalentTree3D.TREES[selected_build.spec]
		hero_details.text=tree.name+" • "+tree.role+"\n\n1 • "+descriptions[0]+"    2 • "+descriptions[1]+"\n3 • "+descriptions[2]+"    R • "+descriptions[3]
		hero_details.tooltip_text=tree.mechanic
		hero_details.mouse_filter=Control.MOUSE_FILTER_PASS
	menu.size = Vector2(minf(560, maxf(420, root.size.x * .54)), maxf(530, menu.get_combined_minimum_size().y))
	menu.position = (root.size - menu.size) * 0.5
	if root.size.x >= 760:
		menu.position.x = 24

func _process(delta: float) -> void:
	arena.dot_status.refresh(arena)
	refresh_static()
	status.text = arena.status_message if arena.status_time > 0 else ""
	arena_status.text = arena.rules.status_text()
	if arena.rules.marks.has(arena.multiplayer.get_unique_id()):
		arena_status.text += " • Maldição da Lua %.0f s" % ceilf(arena.rules.marks[arena.multiplayer.get_unique_id()])

	var player = arena.actors.get(arena.multiplayer.get_unique_id())
	cast_bar.refresh(player,delta,arena.phase=="active")
	player_vitals.visible = player!=null
	var player_count = arena.actors.values().filter(func(actor): return not actor.enemy).size()
	if arena.phase == "lobby":
		result.text = "SALA COOPERATIVA\n%d / 4 jogadores\n%s" % [player_count, "Inicie quando estiver pronto" if arena.multiplayer.is_server() else "Aguardando o anfitrião"]
	elif arena.phase in ["victory", "defeat"]:
		result.text = ("VITÓRIA!" if arena.phase == "victory" else "O GRUPO CAIU") + ("\nDano causado: %d • Absorvido: %d" % [player.total_damage, player.total_absorbed] if player != null else "")
	if player == null:
		boss_vitals.hide()
		return
	var hero: Dictionary = HeroCatalog3D.HEROES[player.hero_id]
	player_vitals.set_actor(player,hero.name.to_upper(),false,arena.dot_status.for_target(player.actor_id))
	player_vitals.advance(delta)
	player_status.text = "%s %d/%d" % [hero.resource, player.fury, hero.cap]
	player_status.tooltip_text = player.passive_status()
	room_status.text = "SOLO" if arena.training else ("ANFITRIÃO • %d / 4" % [player_count] if arena.multiplayer.is_server() else "CONECTADO • COOPERATIVO")
	var boss = arena.actors.get(-1)
	boss_vitals.visible = boss!=null and not boss.dormant
	boss_status.text = ""
	if boss != null:
		if boss.dormant:
			boss_status.text = "JARDIM • PURIFIQUE AS FLORES" if arena.director.is_event() else "COLISEU • ONDAS"
		else:
			boss_vitals.set_actor(boss,arena.encounter.boss_name().to_upper(),false,arena.dot_status.for_target(boss.actor_id))
			boss_vitals.advance(delta)
			if arena.encounter.boss_phase>1: boss_status.text = "FASE %d" % arena.encounter.boss_phase
	var selected_target = arena.actors.get(arena.local_target)
	if selected_target != null and not selected_target.enemy:
		boss_status.text += ("\n" if not boss_status.text.is_empty() else "")+"Alvo: %s • %d/%d" % [HeroCatalog3D.HEROES[selected_target.hero_id].name, selected_target.hp, selected_target.max_hp]
	boss_status.visible = not boss_status.text.is_empty()
	spell_status.text = ""
	if not arena.encounter.kind.is_empty():
		spell_status.text = arena.encounter.NAMES[arena.encounter.kind] + "  %.1f s" % arena.encounter.remaining
	spell_status.visible = not spell_status.text.is_empty()
	for index in 4:
		var id = player.skill_ids()[index]
		var skill: Dictionary = player.ability(id)
		var cd = float(player.cooldowns.get(id, 0))
		var instant_proc = id=="shadow_bolt" and player.kit!=null and player.kit.shadow_ready
		if id=="aff_haunt" and player.kit!=null:instant_proc=player.kit.buffs.has("haunt_proc")
		if instant_proc:cd=0
		var instant_cast=instant_proc or (id=="holy_mend" and player.kit!=null and player.kit.buffs.has("grace_proc") and player.kit.cast_id!=id)
		if id=="marks_aim" and float(skill.cast)==0:instant_cast=true
		var available = player.alive() and cd <= 0 and player.fury >= int(skill.mana)
		var beacon_missing = id=="overload" and (player.kit.beacon_time<=0 or player.position.distance_to(player.kit.beacon)>4.8)
		available=available and not beacon_missing
		var requirement=player.kit.requirement(id,arena.local_target) if not player.build.is_empty() else ""
		available=available and requirement.is_empty()
		var key = ["1", "2", "3", "R"][index]
		skill_buttons[index].bind(id,skill.name,key,Icons.icon(id),Color(hero.color))
		var insufficient = player.fury<int(skill.mana)
		var cost = ("%d %s" % [skill.mana,hero.resource]) if skill.mana>0 else "Sem custo"
		if not player.alive():cost="Caído"
		elif arena.aiming_skill==id:cost="Escolha o chão"
		elif player.kit and player.kit.cast_id==id:cost="Canalizando…" if skill.has("channel") else "Conjurando…"
		elif insufficient:cost="Sem "+hero.resource
		elif beacon_missing:cost="Requer Baliza"
		elif not requirement.is_empty():cost=requirement
		elif instant_cast:cost="%d %s • Instantâneo" % [skill.mana,hero.resource]
		skill_buttons[index].state(available,cd,float(skill.cd),cost,insufficient,instant_cast or arena.aiming_skill==id or (player.kit!=null and player.kit.cast_id==id))
		skill_buttons[index].tooltip_text = skill.description + "\nAlcance: %.2f m • Recarga: %.1f s • %d %s" % [float(skill.range) * 0.01, float(skill.cd), skill.mana, hero.resource]
	attack_button.bind("basic","Ataque","DIR",Icons.basic(player.hero_id,player.build),Color("bfcad4"))
	attack_button.state(player.alive(),0,1,"Ativo" if arena.local_attacking else "Desligado",false,arena.local_attacking)
	attack_button.tooltip_text="Botão direito: ligar ou desligar os ataques básicos."
	var interrupt_cd=float(arena.encounter.interrupts.get(player.actor_id,0))
	interrupt_button.bind("interrupt","Interromper","F",Icons.icon("interrupt"),Color("e7bc91"))
	interrupt_button.state(player.alive() and interrupt_cd<=0,interrupt_cd,16,"Pronto" if interrupt_cd<=0 else "Recarregando",false,arena.encounter.kind in ["channel","overheat"] and interrupt_cd<=0)
	interrupt_button.tooltip_text="F: interrompe Cataclismo e Superaquecimento. Alcance: 2 m para guerreiros e 6,5 m para as demais classes. Recarga: 16 s."

func label(text: String, font_size: int, color: Color = Color("e7e7e4")) -> Label:
	var control = Label.new()
	control.text = text
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_color_override("font_color", color)
	return control

func button(text: String, action: Callable) -> Button:
	var control = Button.new()
	control.text = text
	control.focus_mode = Control.FOCUS_NONE
	control.pressed.connect(action)
	return control
