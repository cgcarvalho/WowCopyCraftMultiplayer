extends Control
const ThemeFactory = preload("res://Scripts/3D/HomeTheme3D.gd")
const Icons = preload("res://Scripts/3D/SkillIcons3D.gd")
const DESCRIPTIONS = {"encounter":"Enfrente um boss na arena escolhida.","expedition":"Três batalhas, um evento e bênçãos.","practice":"Pratique skills e experimente sua build."}
var hud
var arena
var topbar: HBoxContainer
var brand: Label
var subtitle: Label
var mode_heading: Label
var mode_description: Label
var build_guide: VBoxContainer
var build_description: Label
var mode_cards: Dictionary = {}
var hero_row: HBoxContainer
var skills: Array[Button] = []
var hero_badges: Array[Button] = []
var gallery: HBoxContainer
var hero_caption: Label
var solo: Button
var host: Button
var join: Button
var join_panel: PanelContainer
var join_scrim: ColorRect
var join_submit: Button
var join_status: Label
var connection_status: Label
var footer: Label
var preference_path = "user://front_door_3d.cfg"
var previous_focus: Control
var narrow = false
var content_margin: MarginContainer
var mode_row: HBoxContainer
var mode_group = ButtonGroup.new()
var pending_address = ""
var connection_signature: Array = []
var online_panel: PanelContainer
var online_scrim: ColorRect
var online_code: LineEdit
var online_title: Label
var online_status: Label
var online_submit: Button
var creating_online=false

func _ready() -> void:
	arena = hud.arena
	name = "HomeScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = ThemeFactory.create()
	var shade = ColorRect.new(); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material = ShaderMaterial.new(); material.shader = preload("res://Art3D/UI/HomeBackdrop.gdshader"); shade.material = material; add_child(shade)
	build_topbar()
	build_selection()
	build_gallery()
	build_join()
	build_online()
	footer = text("WASD para mover  ·  1 / 2 / 3 / R para skills  ·  Até quatro jogadores",12,Color("a7b7c3"))
	var release_version = preload("res://Scripts/3D/ReleaseInfo3D.gd").installed_version()
	if not release_version.is_empty(): footer.text += "  ·  v" + release_version
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(footer)
	resized.connect(layout)
	layout.call_deferred()
	refresh.call_deferred()
	solo.grab_focus.call_deferred()

func text(value: String, size_: int = 14, color: Color = Color("e8e7e1")) -> Label:
	var label = Label.new(); label.text = value; label.add_theme_font_size_override("font_size",size_); label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE; return label

func action(value: String, callback: Callable) -> Button:
	var button = Button.new(); button.text = value; button.focus_mode = Control.FOCUS_ALL; button.pressed.connect(callback); return button

func build_topbar() -> void:
	topbar = HBoxContainer.new(); topbar.add_theme_constant_override("separation",10); add_child(topbar)
	var title_box = VBoxContainer.new(); title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title_box.add_theme_constant_override("separation",0); topbar.add_child(title_box)
	brand = text("WORLD OF COPYCRAFT",29,Color("efd59f")); brand.add_theme_font_override("font",ThemeFactory.heading()); title_box.add_child(brand)
	subtitle = text("AVENTURAS COOPERATIVAS",11,Color("a4b5c4")); title_box.add_child(subtitle)
	var settings = action("Opções",func(): hud.adventure.toggle_settings()); settings.name = "HomeSettings"; topbar.add_child(settings)
	var quit = action("Sair",func(): get_tree().quit()); quit.name = "QuitGame"; topbar.add_child(quit)

func section(parent: Control) -> VBoxContainer:
	var box = VBoxContainer.new(); box.add_theme_constant_override("separation",5); parent.add_child(box); return box

func build_selection() -> void:
	hud.menu = PanelContainer.new(); hud.menu.name = "AdventureSelection"; hud.menu.theme = theme; add_child(hud.menu)
	content_margin = MarginContainer.new(); hud.menu.add_child(content_margin)
	hud.menu_box = VBoxContainer.new(); hud.menu_box.add_theme_constant_override("separation",8); content_margin.add_child(hud.menu_box)
	var modes = section(hud.menu_box)
	mode_heading = text("ESCOLHA O SEU DESAFIO",12,Color("d6bc8d")); modes.add_child(mode_heading)
	mode_row = HBoxContainer.new(); mode_row.add_theme_constant_override("separation",7); modes.add_child(mode_row)
	var labels = ["Arena\nCombate","Expedição\nJornada","Treino\nPrática"]
	var icons = ["fury_execute","storm_tempest","basic_ranged"]
	for index in arena.director.MODES.size():
		var id: String = arena.director.MODES[index]
		var button = action(labels[index],func():
			arena.director.select_mode(id); hud.static_signature.clear(); refresh())
		button.name = "Mode_"+id; button.theme_type_variation = "ModeCard"; button.toggle_mode = true; button.button_group = mode_group
		button.icon = Icons.icon(icons[index]); button.expand_icon = true; button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; button.custom_minimum_size = Vector2(0,62)
		button.tooltip_text = DESCRIPTIONS[id]; mode_row.add_child(button); mode_cards[id] = button
	mode_description = text("",13,Color("bac8d1")); modes.add_child(mode_description)
	var hero = section(hud.menu_box)
	hero_row = HBoxContainer.new(); hero_row.add_theme_constant_override("separation",8); hero.add_child(hero_row)
	hud.hero_selector = hero_row
	var previous = action("‹",func(): hud.cycle_hero(-1)); previous.custom_minimum_size.x = 34; previous.name = "PreviousHero"; previous.tooltip_text = "Personagem anterior"; hero_row.add_child(previous)
	hud.hero_title = text("",24); hud.hero_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hud.hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hud.hero_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; hero_row.add_child(hud.hero_title)
	var next = action("›",func(): hud.cycle_hero(1)); next.custom_minimum_size.x = 34; next.name = "NextHero"; next.tooltip_text = "Próximo personagem"; hero_row.add_child(next)
	hud.hero_details = text("",13,Color("bfcbd5")); hud.hero_details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; hero.add_child(hud.hero_details)
	var skill_row = HBoxContainer.new(); skill_row.add_theme_constant_override("separation",6); hero.add_child(skill_row)
	for index in 4:
		var button = action(["1","2","3","R"][index],func(): hud.talent_panel.open())
		button.expand_icon = true; button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT; button.add_theme_constant_override("icon_max_width",30); button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; button.custom_minimum_size.y = 38
		button.name = "HomeSkill_"+str(index); skill_row.add_child(button); skills.append(button)
	hud.skin_picker = preload("res://Scripts/3D/SkinPicker3D.gd").new(); hud.skin_picker.name = "SkinPicker"; hero.add_child(hud.skin_picker)
	hud.skin_picker.skin_selected.connect(func(id: String): arena.select_skin(id))
	var custom = HBoxContainer.new(); custom.add_theme_constant_override("separation",6); hero.add_child(custom)
	hud.talent_button = action("Especialização e talentos",func(): hud.talent_panel.open()); hud.talent_button.name = "TalentButton"; hud.talent_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; custom.add_child(hud.talent_button)
	var library = action("Builds salvas",func(): hud.adventure.open_library()); library.name = "HomeBuilds"; custom.add_child(library)
	hud.arena_menu = hud.build_arena_picker(hud.menu_box); hud.arena_menu.name = "ArenaMenu"; hud.arena_menu.custom_minimum_size.x = 120
	build_guide=section(hud.menu_box)
	build_guide.add_child(text("COMO JOGAR",12,Color("d6bc8d")))
	build_description=text("",14,Color("bfcbd5")); build_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; build_guide.add_child(build_description)
	var spacer = Control.new(); spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL; spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.menu_box.add_child(spacer)
	var launch = section(hud.menu_box)
	solo = action("JOGAR SOLO",func(): arena.prepare_build(); arena.start_camp_solo()); solo.name = "SoloButton"; solo.tooltip_text="Prepare sua build no acampamento antes de partir."; solo.theme_type_variation = "PrimaryAction"; solo.custom_minimum_size.y = 42; launch.add_child(solo)
	var online = HBoxContainer.new(); online.add_theme_constant_override("separation",7); launch.add_child(online)
	for data in [["Criar sala online",true],["Entrar com código",false]]:
		var button=action(data[0],func(): open_online(data[1])); button.name="CreateOnline" if data[1] else "JoinOnline"; button.size_flags_horizontal=Control.SIZE_EXPAND_FILL; online.add_child(button)
	var direct=HBoxContainer.new(); direct.add_theme_constant_override("separation",7); launch.add_child(direct)
	host = action("Criar por IP",func(): arena.prepare_build(); arena.host_game()); host.name = "HostButton"; host.size_flags_horizontal = Control.SIZE_EXPAND_FILL; host.tooltip_text = "Convide até três aliados pelo seu IP"; direct.add_child(host)
	join = action("Entrar por IP",open_join); join.name = "OpenJoin"; join.size_flags_horizontal = Control.SIZE_EXPAND_FILL; direct.add_child(join)
	for button in [host,join]:
		button.add_theme_font_size_override("font_size",11)
		var compact=theme.get_stylebox("normal","Button").duplicate(); compact.content_margin_top=3; compact.content_margin_bottom=3; button.add_theme_stylebox_override("normal",compact)
	connection_status = text("",12,Color("f0c797")); connection_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(connection_status)

func build_gallery() -> void:
	gallery = HBoxContainer.new(); gallery.add_theme_constant_override("separation",7); gallery.alignment = BoxContainer.ALIGNMENT_CENTER; add_child(gallery)
	for id in HeroCatalog3D.ORDER:
		var button = action("",func(): hud.choose_hero(id)); button.name = "HeroBadge_"+id; button.theme_type_variation="HeroBadge"; button.icon = Icons.specialization(TalentTree3D.branches(id)[0]); button.expand_icon = true; button.add_theme_constant_override("icon_max_width",30); button.tooltip_text = HeroCatalog3D.HEROES[id].name; gallery.add_child(button); hero_badges.append(button)
	hero_caption = text("",16,Color("e7d5b6")); hero_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(hero_caption)

func build_join() -> void:
	join_scrim = ColorRect.new(); join_scrim.color = Color(0,0,0,.65); join_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); join_scrim.z_index = 14; join_scrim.hide(); add_child(join_scrim)
	join_panel = PanelContainer.new(); join_panel.name = "JoinByIP"; join_panel.z_index = 15; join_panel.hide(); add_child(join_panel)
	var box = section(join_panel); box.add_theme_constant_override("separation",12)
	box.add_child(text("ENTRAR NA AVENTURA",23,Color("efd59f")))
	box.add_child(text("Digite o IP do anfitrião para entrar na sala.",14))
	hud.address = LineEdit.new(); hud.address.name = "HostAddress"; hud.address.placeholder_text = "IP do anfitrião"; hud.address.max_length = 253; hud.address.custom_minimum_size.y = 42
	var preferences = ConfigFile.new(); hud.address.text = "127.0.0.1"
	if preferences.load(preference_path)==OK: hud.address.text = str(preferences.get_value("connection","address","127.0.0.1"))
	box.add_child(hud.address); hud.address.text_submitted.connect(func(_value): submit_join())
	box.add_child(text("Na mesma máquina: 127.0.0.1  ·  Porta UDP 8083",12,Color("a9bccb")))
	join_status = text("",13,Color("f0c797")); join_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; box.add_child(join_status)
	var actions = HBoxContainer.new(); actions.add_theme_constant_override("separation",8); box.add_child(actions)
	var back = action("Voltar",close_join); back.size_flags_horizontal = Control.SIZE_EXPAND_FILL; actions.add_child(back)
	join_submit = action("Entrar na sala",submit_join); join_submit.name = "JoinButton"; join_submit.theme_type_variation = "PrimaryAction"; join_submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; actions.add_child(join_submit)

func open_join() -> void:
	previous_focus = get_viewport().gui_get_focus_owner()
	join_panel.show(); join_scrim.show(); set_base_interactive(false); layout(); hud.address.grab_focus()

func build_online() -> void:
	online_scrim=ColorRect.new(); online_scrim.color=Color(0,0,0,.65); online_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); online_scrim.z_index=14; online_scrim.hide(); add_child(online_scrim)
	online_panel=PanelContainer.new(); online_panel.name="OnlineRoom"; online_panel.z_index=15; online_panel.hide(); add_child(online_panel)
	var box=section(online_panel); box.add_theme_constant_override("separation",12)
	online_title=text("",23,Color("efd59f")); box.add_child(online_title)
	var info=text("Jogue pela internet com até quatro pessoas.\nO anfitrião mantém o jogo aberto durante a partida.",14); info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; box.add_child(info)
	online_code=LineEdit.new(); online_code.name="RoomCode"; online_code.placeholder_text="CÓDIGO DA SALA"; online_code.max_length=9; online_code.custom_minimum_size.y=48; online_code.alignment=HORIZONTAL_ALIGNMENT_CENTER; online_code.add_theme_font_size_override("font_size",24); box.add_child(online_code)
	online_code.text_submitted.connect(func(_value): submit_online())
	online_status=text("",13,Color("f0c797")); online_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; box.add_child(online_status)
	var actions=HBoxContainer.new(); actions.add_theme_constant_override("separation",8); box.add_child(actions)
	var back=action("Voltar",close_online); back.name="CancelOnline"; back.size_flags_horizontal=Control.SIZE_EXPAND_FILL; actions.add_child(back)
	online_submit=action("Entrar na sala",submit_online); online_submit.name="SubmitOnline"; online_submit.theme_type_variation="PrimaryAction"; online_submit.size_flags_horizontal=Control.SIZE_EXPAND_FILL; actions.add_child(online_submit)

func open_online(create: bool) -> void:
	previous_focus=get_viewport().gui_get_focus_owner(); creating_online=create
	online_title.text="CRIAR SALA ONLINE" if create else "ENTRAR COM CÓDIGO"; online_code.visible=not create
	online_panel.show(); online_scrim.show(); set_base_interactive(false); layout()
	if create: submit_online(); online_submit.grab_focus()
	else: online_code.grab_focus()

func submit_online() -> void:
	if arena.connection_pending: return
	arena.prepare_build(); arena.online.start(creating_online,online_code.text)

func close_online() -> void:
	if arena.connection_pending: arena.disconnect_game("Conexão cancelada")
	online_panel.hide(); online_scrim.hide(); set_base_interactive(true)
	if is_instance_valid(previous_focus): previous_focus.grab_focus()
	else: solo.grab_focus()

func close_join() -> void:
	if arena.connection_pending: arena.disconnect_game("Conexão cancelada")
	pending_address = ""
	join_panel.hide(); join_scrim.hide(); set_base_interactive(true)
	if is_instance_valid(previous_focus): previous_focus.grab_focus()
	else: join.grab_focus()

func submit_join() -> void:
	if arena.connection_pending: return
	arena.prepare_build()
	pending_address = hud.address.text.strip_edges()
	if arena.join_game(pending_address)!=OK: pending_address=""

func remember_address() -> void:
	if pending_address.is_empty(): return
	var preferences = ConfigFile.new(); preferences.set_value("connection","address",pending_address); preferences.save(preference_path)
	pending_address = ""

func set_base_interactive(enabled: bool) -> void:
	for control in [hud.menu,topbar,gallery]:
		control.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED
		control.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED

func restore_focus(control: Control = null) -> void:
	if arena.phase!="menu" or join_panel.visible or online_panel.visible or hud.talent_panel.visible or hud.adventure.has_modal(): return
	set_base_interactive(true)
	if is_instance_valid(control) and control.is_visible_in_tree(): control.grab_focus()
	else: solo.grab_focus()

func refresh() -> void:
	if arena == null or hud.menu == null: return
	var hero: Dictionary = HeroCatalog3D.HEROES[arena.selected_hero]
	var build: Dictionary = arena.selected_builds.get(arena.selected_hero,TalentTree3D.default_build(arena.selected_hero))
	if build.is_empty(): build = TalentTree3D.default_build(arena.selected_hero)
	hud.hero_title.text = hero.name
	hud.hero_details.text = TalentTree3D.title(build)+"  ·  "+TalentTree3D.TREES[build.spec].role
	hud.hero_details.tooltip_text = TalentTree3D.TREES[build.spec].mechanic
	build_description.text = TalentTree3D.TREES[build.spec].mechanic
	hud.talent_button.text = "Talentos · "+TalentTree3D.title(build)
	hud.skin_picker.refresh(arena.selected_hero,arena.skin_for(arena.selected_hero),arena.phase=="menu")
	var ids: Array = TalentTree3D.skills(build)
	for index in 4:
		var definition: Dictionary = TalentTree3D.build_ability(build,ids[index])
		skills[index].icon = Icons.icon(ids[index]); skills[index].tooltip_text = definition.name+"\n"+definition.description
	for id in mode_cards: mode_cards[id].set_pressed_no_signal(arena.director.mode==id)
	mode_description.text = DESCRIPTIONS[arena.director.mode]
	hero_caption.text = hero.name+"  ·  "+TalentTree3D.title(build)
	for index in hero_badges.size(): hero_badges[index].modulate = Color.WHITE if HeroCatalog3D.ORDER[index]==arena.selected_hero else Color("94a7b8")
	host.tooltip_text = "Abra um treino para até quatro jogadores" if arena.director.mode=="practice" else "Convide até três aliados pelo seu IP"
	solo.text = "TREINAR SOLO" if arena.director.mode=="practice" else "JOGAR SOLO"
	join.disabled = false
	layout()

func layout() -> void:
	if hud.menu == null or topbar == null: return
	narrow = size.x<1100 or size.y<650
	var margin = 18.0 if narrow else 32.0
	var top = 68.0 if narrow else 94.0
	var width = clampf(size.x*.44,350,600)
	width = minf(width,size.x-margin*2)
	topbar.position = Vector2(margin,14 if narrow else 22); topbar.size = Vector2(size.x-margin*2,44 if narrow else 58)
	brand.add_theme_font_size_override("font_size",21 if narrow else 29)
	subtitle.add_theme_font_size_override("font_size",9 if narrow else 11)
	mode_heading.visible = size.y>=580
	build_guide.visible=size.y>=700
	hud.menu.position = Vector2(margin,top); hud.menu.size = Vector2(width,clampf(size.y-top-32,430,640))
	for edge in ["left","right","top","bottom"]: content_margin.add_theme_constant_override("margin_"+edge,0 if narrow else 2)
	hud.menu_box.add_theme_constant_override("separation",5 if narrow else 8)
	hud.hero_title.add_theme_font_size_override("font_size",20 if narrow else 24)
	hud.hero_details.add_theme_font_size_override("font_size",12 if narrow else 13)
	hud.hero_details.visible = size.y>=580
	for id in mode_cards:
		mode_cards[id].custom_minimum_size.y = 48 if narrow else 62
		mode_cards[id].add_theme_font_size_override("font_size",11 if narrow else 13)
		mode_cards[id].add_theme_constant_override("icon_max_width",18 if narrow else 25)
	for button in skills:
		button.custom_minimum_size.y = 28 if narrow else 38; button.add_theme_constant_override("icon_max_width",23 if narrow else 30)
	solo.custom_minimum_size.y = 34 if narrow else 42
	var right_start = hud.menu.get_rect().end.x+16
	var right_width = maxf(120,size.x-right_start-margin)
	connection_status.position = Vector2(right_start,top+8); connection_status.size = Vector2(right_width,54)
	var badge_size = clampf((right_width-7*(hero_badges.size()-1))/maxi(1,hero_badges.size()),27,48)
	for button in hero_badges: button.custom_minimum_size = Vector2(badge_size,badge_size); button.add_theme_constant_override("icon_max_width",maxi(18,int(badge_size)-8))
	gallery.position = Vector2(right_start,size.y-90); gallery.size = Vector2(right_width,badge_size)
	hero_caption.position = Vector2(right_start,size.y-124); hero_caption.size = Vector2(right_width,24)
	hero_caption.add_theme_font_size_override("font_size",13 if narrow else 16)
	footer.position = Vector2(margin,size.y-22); footer.size = Vector2(size.x-margin*2,18)
	footer.add_theme_font_size_override("font_size",10 if narrow else 12)
	join_panel.size = Vector2(minf(480,size.x-36),join_panel.get_combined_minimum_size().y)
	join_panel.position = ((size-join_panel.size)*.5).round()
	online_panel.size=Vector2(minf(480,size.x-36),online_panel.get_combined_minimum_size().y)
	online_panel.position=((size-online_panel.size)*.5).round()

func _process(_delta: float) -> void:
	var returning = not visible and arena.phase=="menu"
	visible = arena.phase=="menu"
	if not visible:
		if join_panel.visible: join_panel.hide(); join_scrim.hide(); set_base_interactive(true)
		if online_panel.visible: online_panel.hide(); online_scrim.hide(); set_base_interactive(true)
		return
	var modal = hud.talent_panel!=null and hud.talent_panel.visible or hud.adventure!=null and hud.adventure.has_modal()
	set_base_interactive(not modal and not join_panel.visible and not online_panel.visible)
	if returning and not modal: solo.grab_focus.call_deferred()
	var next_signature = [arena.status_time>0,arena.status_message,arena.connection_pending,join_panel.visible,online_panel.visible,creating_online]
	if next_signature!=connection_signature:
		connection_signature=next_signature
		connection_status.text = arena.status_message if arena.status_time>0 and not join_panel.visible and not online_panel.visible else ""
		connection_status.visible = not connection_status.text.is_empty()
		join_status.text = arena.status_message if arena.status_time>0 else ""
		online_status.text=arena.status_message if arena.status_time>0 or arena.connection_pending else ""
		online_submit.disabled=arena.connection_pending
		online_code.editable=not arena.connection_pending
		online_submit.text="Conectando…" if arena.connection_pending else ("Criar sala" if creating_online else "Entrar na sala")
		join_submit.disabled = arena.connection_pending
		join_submit.text = "Conectando…" if arena.connection_pending else "Entrar na sala"
		layout()
