extends Control
var hud
var arena
var settings: PanelContainer
var library: PanelContainer
var report_panel: PanelContainer
var library_box: VBoxContainer
var report_text: RichTextLabel
var meter: Control
var party: VBoxContainer
var party_buttons: Dictionary = {}
var blessing_row: HBoxContainer
var blessing_buttons: Dictionary = {}
var progress_label: Label
var rescue_label: Label
var last_phase = ""
var last_library_hero = ""
var name_edit: LineEdit
var selected_slot = 0
var damage_toggle: CheckButton
var scrim: ColorRect
var modal_focus_owner: Control
var active_modal: Control
var refill_button: Button
var stop_button: Button
var return_camp: Button
var settings_title: Label
var settings_notice: Label
var settings_close: Button

func _ready() -> void:
	arena = hud.arena
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim = ColorRect.new(); scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scrim.color = Color(0,0,0,.55); scrim.mouse_filter = Control.MOUSE_FILTER_STOP; scrim.z_index = 19; scrim.hide(); add_child(scrim)
	settings = panel(440); var settings_box = column(settings)
	settings_title=hud.label("OPÇÕES",21); settings_box.add_child(settings_title)
	hud.camera_shake.reparent(settings_box); hud.quality_picker.reparent(settings_box)
	settings_notice=hud.label("",12); settings_box.add_child(settings_notice)
	refill_button = hud.button("Treino: restaurar vida, recurso e recargas",func(): arena.director.refill_practice(1)); settings_box.add_child(refill_button)
	damage_toggle = CheckButton.new(); damage_toggle.text = "Treino: simular dano recebido"; damage_toggle.toggled.connect(func(enabled): arena.director.practice_damage=enabled); settings_box.add_child(damage_toggle)
	stop_button = hud.button("Encerrar treino e ver relatório",func():
		settings.hide(); arena.finish_round("victory")); settings_box.add_child(stop_button)
	settings_box.add_child(hud.button("Relatório da última luta",open_report))
	settings_box.add_child(hud.button("Builds salvas",open_library))
	settings_box.add_child(hud.label("WASD mover • 1/2/3/R skills • F interromper\nM marcar chão • E interagir/resgatar • Roda zoom",12))
	return_camp=hud.button("Nova preparação • Acampamento",func(): settings.hide(); arena.camp.enter()); return_camp.tooltip_text="Retorna com o grupo ao acampamento e reinicia o percurso, sem as bênçãos da expedição anterior."; settings_box.add_child(return_camp)
	hud.leave_button.reparent(settings_box)
	settings_close=hud.button("Fechar • Esc",toggle_settings); settings_box.add_child(settings_close)
	var options = hud.button("Opções • Esc",toggle_settings); options.name = "OptionsButton"; hud.room_status.get_parent().add_child(options)
	library = panel(500); library_box = column(library)
	report_panel = panel(650); var report_box = column(report_panel)
	report_box.add_child(hud.label("RESUMO DO COMBATE",22))
	report_text = RichTextLabel.new(); report_text.bbcode_enabled = true; report_text.custom_minimum_size = Vector2(0,310); report_text.fit_content = false; report_box.add_child(report_text)
	report_box.add_child(hud.button("Fechar",func(): report_panel.hide()))
	meter = preload("res://Scripts/3D/SpecializationMeter3D.gd").new(); meter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hud.bottom.add_child(meter); hud.bottom.move_child(meter,hud.skill_bar.get_index())
	hud.cast_bar.reparent(hud.bottom); hud.bottom.move_child(hud.cast_bar,hud.skill_bar.get_index())
	hud.cast_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	party = VBoxContainer.new(); party.position = Vector2(24,170); party.add_theme_constant_override("separation",5); add_child(party)
	progress_label = hud.label("",14,Color("eed29e")); progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.bottom.add_child(progress_label); hud.bottom.move_child(progress_label,0)
	rescue_label = hud.label("",15,Color("8ee4c1")); rescue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.bottom.add_child(rescue_label); hud.bottom.move_child(rescue_label,1)
	blessing_row = HBoxContainer.new(); blessing_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); blessing_row.add_theme_constant_override("separation",8); add_child(blessing_row)
	for id in arena.director.BLESSINGS:
		var data: Dictionary = arena.director.BLESSINGS[id]
		var button = hud.button(data.name,func(): arena.request_blessing(id))
		button.custom_minimum_size = Vector2(170,56); button.tooltip_text = data.text
		blessing_row.add_child(button); blessing_buttons[id] = button

func panel(width: float) -> PanelContainer:
	var value = PanelContainer.new(); value.name = "AdventurePanel"; value.custom_minimum_size.x = width; value.set_meta("preferred_width",width); value.mouse_filter = Control.MOUSE_FILTER_STOP; value.z_index = 20; value.hide(); add_child(value); return value

func column(parent: Control) -> VBoxContainer:
	var box = VBoxContainer.new(); box.add_theme_constant_override("separation",8); parent.add_child(box); return box

func has_modal() -> bool: return settings.visible or library.visible or report_panel.visible

func toggle_settings() -> void:
	if report_panel.visible: report_panel.hide(); return
	if library.visible: library.hide(); return
	if not settings.visible: modal_focus_owner=get_viewport().gui_get_focus_owner()
	settings.visible = not settings.visible
	if settings.visible: arena.local_attacking = false; arena.command_queue.clear(arena.multiplayer.get_unique_id())

func open_library() -> void:
	if arena.phase == "active": return
	if not has_modal(): modal_focus_owner=get_viewport().gui_get_focus_owner()
	active_modal=null # Saving rebuilds the visible panel; establish focus on its new controls.
	settings.hide()
	for child in library_box.get_children(): library_box.remove_child(child); child.queue_free()
	var hero: String = arena.selected_hero
	last_library_hero = hero
	library_box.add_child(hud.label("BUILDS • "+HeroCatalog3D.HEROES[hero].name,22))
	if arena.build_library.recovered: library_box.add_child(hud.label("Biblioteca recuperada da cópia de segurança.",13))
	if arena.build_library.read_only: library_box.add_child(hud.label("Biblioteca de versão mais recente: arquivo preservado.",13))
	var entries: Array = arena.build_library.slots.get(hero,[])
	for index in 3:
		var row = HBoxContainer.new(); library_box.add_child(row)
		var caption = "%d • %s" % [index+1,entries[index].name if index<entries.size() else "Vazio"]
		var load_button = hud.button(caption,func():
			if index<entries.size() and arena.select_build(entries[index].build): library.hide())
		load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; load_button.disabled = index>=entries.size(); row.add_child(load_button)
		row.add_child(hud.button("Salvar aqui",func(): selected_slot=index; save_slot()))
	name_edit = LineEdit.new(); name_edit.max_length = 30; name_edit.placeholder_text = "Nome para a build atual"; library_box.add_child(name_edit)
	library_box.add_child(hud.label("Três builds por personagem • salvas neste computador",12))
	library_box.add_child(hud.button("Fechar",func(): library.hide()))
	library.show()

func save_slot() -> void:
	var hero: String = arena.selected_hero
	var build: Dictionary = arena.selected_builds.get(hero,TalentTree3D.default_build(hero))
	var entries: Array = arena.build_library.slots.get(hero,[])
	if selected_slot>entries.size(): arena.message("Salve primeiro no próximo espaço vazio."); return
	var error: int = arena.build_library.save_build(hero,name_edit.text,build,selected_slot)
	arena.message("Build salva" if error==OK else "Não foi possível salvar a build: "+error_string(error))
	open_library()

func open_report() -> void:
	if not has_modal(): modal_focus_owner=get_viewport().gui_get_focus_owner()
	settings.hide()
	var report: Dictionary = arena.director.metrics.report
	if report.is_empty():
		report_text.text = "O relatório aparece ao concluir um encontro ou encerrar o treino."
	else:
		var duration = maxf(.001,float(report.duration))
		var lines: Array[String] = ["[b]%s[/b] • %.1f s\n" % ["Vitória" if report.result=="victory" else "Derrota",duration]]
		for id in report.players:
			var p: Dictionary = report.players[id]
			lines.append("[color=#eed29e][b]%s[/b][/color]\nDano %d • DPS %.1f • Cura %d • HPS %.1f\nProteção absorvida %d • Recebido %d • Mortes %d\nInterrupções %d • Mecânicas %d • DoTs ativos %.0f%%\nRecurso no máximo %.1f s • Sobrecura %d" % [p.name,p.damage,float(p.damage)/duration,p.healing,float(p.healing)/duration,p.absorbed,p.received,p.deaths,p.interrupts,p.mechanics,float(p.dot_time)/maxf(.001,float(p.alive_time))*100,p.resource_full,p.overheal])
			for skill in p.skills:
				var definition: Dictionary = HeroCatalog3D.ability(skill)
				lines.append("  %s: %d" % [definition.get("name", "Ataques básicos" if skill in ["attack","basic","offhand"] else skill),p.skills[skill]])
			lines.append("")
		report_text.text = "\n".join(lines)+"\nProteção corresponde ao escudo consumido no personagem. DoTs: tempo com pelo menos um efeito próprio ativo."
	report_panel.show()

func refresh_party() -> void:
	var ids: Array = []
	for actor in arena.actors.values():
		if actor.enemy or actor.actor_id == arena.multiplayer.get_unique_id(): continue
		ids.append(actor.actor_id)
		if not party_buttons.has(actor.actor_id):
			var button = hud.button("",func(): arena.local_target=actor.actor_id)
			button.custom_minimum_size = Vector2(180,44); button.add_theme_font_size_override("font_size",12); party.add_child(button); party_buttons[actor.actor_id]=button
		var title: String = HeroCatalog3D.HEROES[actor.hero_id].name
		party_buttons[actor.actor_id].text = "%s • %d/%d\n%s" % [title,actor.hp,actor.max_hp,TalentTree3D.title(actor.build) if actor.alive() else "Caído • aproxime-se e use E"]
	for id in party_buttons.keys():
		if not ids.has(id): party_buttons[id].queue_free(); party_buttons.erase(id)
	party.visible = arena.phase == "active"

func _process(_delta: float) -> void:
	if arena == null: return
	var director = arena.director
	settings_title.text = "OPÇÕES" if arena.phase=="menu" else "OPÇÕES DA PARTIDA"
	settings_notice.text = "Ajuste a apresentação do jogo neste computador." if arena.phase=="menu" else "O combate online continua enquanto este menu está aberto."
	settings_close.text = "Fechar • Esc" if arena.phase=="menu" else "Continuar • Esc"
	hud.leave_button.visible = arena.phase!="menu"
	scrim.visible = has_modal()
	update_modal_focus()
	hud.tips.visible = arena.phase!="active" and not arena.camp.active()
	hud.status.visible=not arena.camp.active()
	if arena.camp.active(): hud.arena_status.hide()
	return_camp.visible=arena.phase in ["victory","defeat"] and arena.multiplayer.is_server()
	if arena.phase=="active": hud.arena_status.visible = not arena.rules.hazards.is_empty() or arena.rules.ward_active() or arena.rules.stage in ["waves","event"] or (arena.selected_arena=="forge" and arena.rules.valves.any(func(until): return float(until)>arena.rules.clock))
	if director.mode=="expedition" and director.started:
		hud.arena_menu.disabled = true; hud.arena_lobby.disabled = true
	var player = arena.actors.get(arena.multiplayer.get_unique_id())
	meter.refresh(player); meter.visible = meter.visible and arena.is_simulating()
	if arena.camp.active(): meter.visible=meter.visible and player!=null and player.position.distance_to(arena.camp.STATIONS.training)<4 and not arena.camp.ready.get(arena.multiplayer.get_unique_id(),false)
	hud.bottom.offset_top = -maxf(232,hud.bottom.get_combined_minimum_size().y+16)
	refresh_party()
	progress_label.text = "EXPEDIÇÃO • %d/4 • %s" % [director.step+1,ArenaCatalog3D.definition(arena.selected_arena).name] if director.mode=="expedition" and arena.phase in ["active","victory","defeat"] else ("TREINO • alvo imóvel • M marca o chão • Esc opções" if director.mode=="practice" and arena.phase=="active" else "")
	progress_label.visible = not progress_label.text.is_empty()
	rescue_label.text = ""
	var own: int = arena.multiplayer.get_unique_id()
	if director.support.rescues.has(own): rescue_label.text = "Resgatando aliado %.1f / 3 s • mover-se ou sofrer dano interrompe" % director.support.rescues[own].time
	rescue_label.visible = not rescue_label.text.is_empty()
	blessing_row.visible = arena.phase=="victory" and director.mode=="expedition" and not director.completed
	for id in blessing_buttons:
		blessing_buttons[id].disabled = director.choices.has(own) or director.has_blessing(own,id)
		blessing_buttons[id].text = ("✓ " if director.has_blessing(own,id) else "")+director.BLESSINGS[id].name
	if blessing_row.visible:
		hud.start_button.offset_top = 190; hud.start_button.offset_bottom = 238
		hud.start_button.text = "Continuar expedição" if director.can_continue() else "Aguardando bênçãos"
		hud.start_button.disabled = not director.can_continue()
	else: hud.start_button.disabled = false
	if director.completed and arena.phase=="victory": hud.result.text = "EXPEDIÇÃO CONCLUÍDA!"; hud.start_button.text = "Nova expedição"
	refill_button.visible = director.mode=="practice" and arena.phase=="active" and arena.multiplayer.is_server()
	damage_toggle.visible = refill_button.visible; stop_button.visible = refill_button.visible
	if arena.phase != last_phase:
		if arena.phase in ["victory","defeat"] and not director.metrics.report.is_empty(): open_report()
		if arena.phase in ["menu","active"]: report_panel.hide(); library.hide()
		last_phase = arena.phase
	for value in [settings,library,report_panel]:
		var width = minf(float(value.get_meta("preferred_width")),maxf(280,size.x-32))
		value.custom_minimum_size.x = width
		value.size = Vector2(width,value.get_combined_minimum_size().y)
		value.position = ((size-value.size)*.5).round()
	blessing_row.size = blessing_row.get_combined_minimum_size()
	blessing_row.position = Vector2((size.x-blessing_row.size.x)*.5,size.y*.5+116)

func update_modal_focus() -> void:
	var panel: Control = report_panel if report_panel.visible else (library if library.visible else (settings if settings.visible else null))
	if panel==active_modal: return
	active_modal=panel
	if panel==null:
		if arena.phase=="menu": hud.home.restore_focus.call_deferred(modal_focus_owner)
		elif is_instance_valid(modal_focus_owner) and modal_focus_owner.is_visible_in_tree(): modal_focus_owner.grab_focus.call_deferred()
		modal_focus_owner=null
		return
	var controls: Array[Control] = []
	for child in panel.find_children("*","Control",true,false):
		if child is BaseButton and not child.disabled or child is LineEdit:
			child.focus_mode=Control.FOCUS_ALL
			if child.is_visible_in_tree(): controls.append(child)
	for index in controls.size():
		controls[index].focus_next=controls[(index+1)%controls.size()].get_path()
		controls[index].focus_previous=controls[posmod(index-1,controls.size())].get_path()
	if not controls.is_empty(): controls[0].grab_focus.call_deferred()
