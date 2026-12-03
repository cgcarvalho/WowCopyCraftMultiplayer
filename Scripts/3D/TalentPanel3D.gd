extends Control

var arena: Node3D
var panel: Panel
var content: VBoxContainer
var chosen_spec = ""
var choices: Array = [0,0,0]
var hero = ""
var node_buttons: Array[Button] = []

func _ready() -> void:
	name="TalentPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim=ColorRect.new()
	dim.color=Color(0.02,0.04,0.07,0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel=Panel.new();add_child(panel)
	var frame=StyleBoxFlat.new();frame.bg_color=Color("14202cfc");frame.border_color=Color("71838e")
	frame.set_border_width_all(1);frame.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel",frame)
	content=VBoxContainer.new();content.add_theme_constant_override("separation",5);panel.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left=16;content.offset_right=-16;content.offset_top=12;content.offset_bottom=-12
	resized.connect(arrange)
	hide()

func arrange() -> void:
	if panel==null:return
	panel.size=Vector2(minf(960,size.x-24),minf(560,size.y-24))
	panel.position=Vector2((size.x-panel.size.x)*0.5,12)
	if visible:rebuild()

func open() -> void:
	if arena.phase=="active":return
	hero=arena.selected_hero
	var build=arena.selected_builds.get(hero,{})
	chosen_spec=build.get("spec",TalentTree3D.branches(hero)[0])
	choices=build.get("choices",[0,0,0]).duplicate()
	show();arrange()

func text(value: String,font: int = 13) -> Label:
	var label=Label.new();label.text=value;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font)
	return label

func rebuild() -> void:
	for child in content.get_children():content.remove_child(child);child.queue_free()
	node_buttons.clear()
	var compact=size.y<650
	var header=HBoxContainer.new();content.add_child(header)
	var title=text("TALENTOS • "+HeroCatalog3D.HEROES[hero].name,18)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	var close=Button.new();close.text="Fechar";close.pressed.connect(hide);header.add_child(close)
	var branches=HBoxContainer.new();content.add_child(branches)
	for id in TalentTree3D.branches(hero):
		var branch=TalentTree3D.TREES[id]
		var button=Button.new();button.text=branch.name+" • "+branch.role
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode=true;button.button_pressed=id==chosen_spec
		button.pressed.connect(func():chosen_spec=id;choices=[0,0,0];rebuild())
		branches.add_child(button)
	var tree=TalentTree3D.TREES[chosen_spec]
	content.add_child(text(tree.mechanic,12 if compact else 14))
	var loadout=HBoxContainer.new();loadout.add_theme_constant_override("separation",8);content.add_child(loadout)
	for id in TalentTree3D.skills({"spec":chosen_spec,"choices":choices}):
		var skill=HeroCatalog3D.ability(id)
		var cell=HBoxContainer.new();cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL;loadout.add_child(cell)
		var icon=TextureRect.new();icon.texture=preload("res://Scripts/3D/SkillIcons3D.gd").icon(id)
		icon.custom_minimum_size=Vector2(32,32);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(icon)
		var label=text(skill.name,11 if compact else 13);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;cell.add_child(label)
		cell.tooltip_text=skill.description+"\nRecarga %.1f s • Custo %d • Conjuração %.1f s" % [skill.cd,skill.mana,skill.cast]
	content.add_child(text("Escolha um talento por linha. O último pode substituir seu ultimate.",11 if compact else 13))
	for tier in 3:
		var row=HBoxContainer.new();row.add_theme_constant_override("separation",8);content.add_child(row)
		for option in 2:
			var node=tree.nodes[tier][option]
			var button=Button.new();button.name="Tier%dChoice%d" % [tier,option]
			button.custom_minimum_size=Vector2(0,64 if compact else 80)
			button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			button.toggle_mode=true;button.button_pressed=choices[tier]==option
			var style=StyleBoxFlat.new();style.bg_color=Color("263e4e") if button.button_pressed else Color("16212e")
			style.border_color=Color("e9c58a") if button.button_pressed else Color("526575")
			style.set_border_width_all(2 if button.button_pressed else 1);style.set_corner_radius_all(5)
			button.add_theme_stylebox_override("normal",style);button.add_theme_stylebox_override("pressed",style)
			var body=VBoxContainer.new();body.mouse_filter=Control.MOUSE_FILTER_IGNORE
			body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			body.offset_left=9;body.offset_right=-9;body.offset_top=5;body.offset_bottom=-5
			button.add_child(body)
			body.add_child(text("%d • %s" % [tier+1,node[1]],12 if compact else 14))
			body.add_child(text(node[2],11 if compact else 12))
			button.pressed.connect(func():choices[tier]=option;rebuild())
			row.add_child(button);node_buttons.append(button)
	var footer=HBoxContainer.new();content.add_child(footer)
	var hint=text("3/3 escolhas • Troca gratuita fora do combate",11 if compact else 13)
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL;footer.add_child(hint)
	var apply=Button.new();apply.name="ApplyBuild";apply.text="Aplicar "+tree.name
	apply.pressed.connect(func():
		if arena.select_build({"spec":chosen_spec,"choices":choices.duplicate()}):hide())
	footer.add_child(apply)
	panel.size=Vector2(minf(960,size.x-24),minf(560,size.y-24))
	panel.position=Vector2((size.x-panel.size.x)*0.5,maxf(8,(size.y-panel.size.y)*0.5))

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide();get_viewport().set_input_as_handled()
