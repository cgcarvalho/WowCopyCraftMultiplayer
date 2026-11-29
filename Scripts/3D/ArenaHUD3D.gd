extends CanvasLayer

var arena: Node3D
var root: Control
var menu: PanelContainer
var menu_box: VBoxContainer
var address: LineEdit
var status: Label
var player_status: Label
var boss_status: Label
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

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme = Theme.new()
	theme.default_font_size = 16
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
	player_status = label("", 18)
	player_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_status.custom_minimum_size.x = 240
	row.add_child(player_status)
	var center = VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(center)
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
	bottom = VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.offset_top = -184
	bottom.offset_bottom = -16
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 7)
	root.add_child(bottom)
	status = label("", 15, Color("f1d4a6"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(status)
	var tips = label("WASD mover   •   Clique / Tab alvo   •   Botão direito ataque   •   1 2 3 R habilidades   •   F interromper   •   Roda zoom", 13)
	tips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(tips)
	skill_bar = GridContainer.new()
	skill_bar.columns = 6
	skill_bar.add_theme_constant_override("h_separation", 8)
	skill_bar.add_theme_constant_override("v_separation", 6)
	bottom.add_child(skill_bar)
	var keys = ["1", "2", "3", "R"]
	for index in 4:
		var id = Tiagolas3D.SKILLS[index]
		var skill: Dictionary = Tiagolas3D.MOVES[id]
		var control = button(keys[index] + "  " + skill.name, func(): arena.request_skill(id))
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		control.custom_minimum_size = Vector2(160, 78)
		control.tooltip_text = skill.description.replace("360 unidades", "3,6 m").replace("150", "1,5 m").replace("180", "1,8 m") + "\nRecarga: %d s • Fúria: %d" % [skill.cd, skill.mana]
		skill_buttons.append(control)
		skill_bar.add_child(control)
	attack_button = button("Ataque\nDesligado", func(): arena.local_attacking = not arena.local_attacking)
	skill_bar.add_child(attack_button)
	interrupt_button = button("F\nInterromper", func(): arena.request_skill("interrupt"))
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
	root.resized.connect(resize_layout)
	resize_layout()

func build_menu() -> void:
	menu = PanelContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.offset_left = -280
	menu.offset_right = 280
	menu.offset_top = -240
	menu.offset_bottom = 240
	root.add_child(menu)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 12)
	menu.add_child(menu_box)
	menu_box.add_child(label("WORLD OF COPYCRAFT / 3D", 14, Color("e8c593")))
	menu_box.add_child(label("Tiagolas, Lâminas Gêmeas", 27))
	var subtitle = label("Arena 3D • câmera elevada • cooperativo para 2\nModelo do Blender com nove animações esqueléticas", 15)
	menu_box.add_child(subtitle)
	menu_box.add_child(button("Jogar solo", func(): arena.start_solo()))
	menu_box.add_child(button("Criar sala para dois", func(): arena.host_game()))
	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "IP do anfitrião"
	address.max_length = 253
	address.tooltip_text = "Na mesma máquina: 127.0.0.1. Na rede local: IP do anfitrião. UDP 8083."
	menu_box.add_child(address)
	menu_box.add_child(button("Entrar na sala", func(): arena.join_game(address.text)))
	menu_box.add_child(button("Voltar ao jogo 2D", func(): arena.return_to_2d()))
	menu_box.add_child(label("Protótipo de migração • Tiagolas e sentinela provisória", 12, Color("a5b3c0")))

func resize_layout() -> void:
	var small = root.size.x < 1100
	skill_bar.columns = 3 if small else 6
	bottom.offset_top = -270 if small else -184
	player_status.add_theme_font_size_override("font_size", 14 if small else 18)
	boss_status.add_theme_font_size_override("font_size", 14 if small else 19)
	spell_status.add_theme_font_size_override("font_size", 13 if small else 17)
	for control in skill_buttons:
		control.custom_minimum_size.x = 125 if small else 160
		control.add_theme_font_size_override("font_size", 12 if small else 16)
	player_status.custom_minimum_size.x = 190 if small else 240

func has_text_focus() -> bool:
	return root.get_viewport().gui_get_focus_owner() is LineEdit

func _process(_delta: float) -> void:
	menu.visible = arena.phase == "menu"
	header.visible = not menu.visible
	skill_bar.visible = arena.phase == "active"
	status.text = arena.status_message if arena.status_time > 0 else ""
	start_button.visible = arena.phase in ["lobby", "victory", "defeat"] and arena.multiplayer.is_server()
	start_button.text = "Começar combate" if arena.phase == "lobby" else "Jogar novamente"
	result.visible = arena.phase in ["lobby", "victory", "defeat"]
	var player = arena.actors.get(arena.multiplayer.get_unique_id())
	if arena.phase == "lobby":
		result.text = "SALA COOPERATIVA\n%d / 2 jogadores\n%s" % [arena.actors.size() - 1, "Inicie quando estiver pronto" if arena.multiplayer.is_server() else "Aguardando o anfitrião"]
	elif arena.phase in ["victory", "defeat"]:
		result.text = ("VITÓRIA!" if arena.phase == "victory" else "O GRUPO CAIU") + ("\nDano causado: %d • Absorvido: %d" % [player.total_damage, player.total_absorbed] if player != null else "")
	if player == null:
		return
	player_status.text = "TIAGOLAS\nVida %d/%d  •  Escudo %d\nFúria %d  •  Cadência %d/3" % [player.hp, player.max_hp, player.shield, player.fury, player.cadence]
	room_status.text = "SOLO" if arena.training else ("ANFITRIÃO • %d / 2" % [arena.actors.size() - 1] if arena.multiplayer.is_server() else "CONECTADO • COOPERATIVO")
	var boss = arena.actors.get(-1)
	if boss != null:
		boss_status.text = "SENTINELA • MECÂNICAS DE JEFFERSON\n%d / %d" % [boss.hp, boss.max_hp]
	spell_status.text = ""
	if not arena.encounter.kind.is_empty():
		spell_status.text = arena.encounter.NAMES[arena.encounter.kind] + "  %.1f s" % arena.encounter.remaining
	for index in 4:
		var id = Tiagolas3D.SKILLS[index]
		var skill: Dictionary = Tiagolas3D.MOVES[id]
		var cd = float(player.cooldowns.get(id, 0))
		var available = player.alive() and cd <= 0 and player.fury >= int(skill.mana)
		skill_buttons[index].disabled = not available
		var key = ["1", "2", "3", "R"][index]
		skill_buttons[index].text = key + "  " + skill.name + ("\n%.1f s" % cd if cd > 0 else "\n%d Fúria" % skill.mana)
	attack_button.text = "Ataque\n" + ("Ativo" if arena.local_attacking else "Desligado")
	interrupt_button.text = "F\n" + ("%.1f s" % arena.encounter.interrupts.get(player.actor_id, 0) if float(arena.encounter.interrupts.get(player.actor_id, 0)) > 0 else "Interromper")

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
