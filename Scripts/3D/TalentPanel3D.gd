extends Control

const Icons=preload("res://Scripts/3D/SkillIcons3D.gd")
const Tile=preload("res://Scripts/3D/TalentIcon3D.gd")
var arena: Node3D
var panel: Panel
var content: VBoxContainer
var chosen_spec = ""
var choices: Array = [0,0,0]
var hero = ""
var node_buttons: Array[Button] = []
var skill_buttons: Array[Button] = []
var tree_area: Control
var skill_grid: GridContainer
var tip: PanelContainer
var tip_title: Label
var tip_category: Label
var tip_body: Label
var tip_detail: Label
var tip_state: Label
var tip_tile: Button
var tip_timer: Timer
var previous_focus: Control

func _ready() -> void:
	name="TalentPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim=ColorRect.new();dim.color=Color(0.02,0.04,0.07,0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(dim)
	panel=Panel.new();add_child(panel)
	panel.add_theme_stylebox_override("panel",box(Color("101d2b"),Color("607485"),1,16))
	content=VBoxContainer.new();content.add_theme_constant_override("separation",10);panel.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left=22;content.offset_right=-22;content.offset_top=16;content.offset_bottom=-16
	build_tooltip()
	tip_timer=Timer.new();tip_timer.one_shot=true;tip_timer.wait_time=0.14;add_child(tip_timer)
	tip_timer.timeout.connect(func():if is_instance_valid(tip_tile):show_tip(tip_tile))
	resized.connect(arrange)
	visibility_changed.connect(func():
		if not visible:
			hide_tip()
			if arena.hud!=null: arena.hud.home.restore_focus.call_deferred(previous_focus))
	hide()

func box(background: Color,border: Color,width: int,padding: int = 0) -> StyleBoxFlat:
	var result=StyleBoxFlat.new();result.bg_color=background;result.border_color=border
	result.set_border_width_all(width);result.set_corner_radius_all(10)
	result.set_content_margin_all(padding)
	return result

func arrange() -> void:
	if panel==null:return
	panel.size=Vector2(minf(900,size.x-24),minf(580,size.y-24))
	panel.position=(size-panel.size)*0.5
	if visible:rebuild()

func open() -> void:
	if arena.phase=="active":return
	previous_focus=get_viewport().gui_get_focus_owner()
	hero=arena.selected_hero
	var build=arena.selected_builds.get(hero,{})
	chosen_spec=build.get("spec",TalentTree3D.branches(hero)[0])
	choices=build.get("choices",TalentTree3D.default_choices(chosen_spec)).duplicate()
	show();arrange()
	content.find_child("Branch_"+chosen_spec,true,false).grab_focus.call_deferred()

func text(value: String,font: int = 13,color: Color = Color("c2ced9")) -> Label:
	var label=Label.new();label.text=value;label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font);label.add_theme_color_override("font_color",color)
	return label

func rebuild() -> void:
	hide_tip()
	for child in content.get_children():content.remove_child(child);child.queue_free()
	node_buttons.clear();skill_buttons.clear()
	var compact=size.y<650
	var header=HBoxContainer.new();content.add_child(header)
	var title=text("TALENTOS  /  "+HeroCatalog3D.HEROES[hero].name,20,Color("f5e4bf"))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	var close=Button.new();close.text="Fechar";close.pressed.connect(hide);header.add_child(close)
	var branches=HBoxContainer.new();branches.add_theme_constant_override("separation",12);content.add_child(branches)
	for id in TalentTree3D.branches(hero):
		var branch=TalentTree3D.TREES[id]
		var button=Tile.new();button.name="Branch_"+id
		button.title=branch.name;button.category=branch.role;button.description=branch.mechanic
		button.detail="Especialização • transforma suas quatro habilidades"
		button.chosen=id==chosen_spec;button.art=Icons.specialization(id)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.custom_minimum_size.y=60
		branches.add_child(button)
		button.sprite.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		button.sprite.position=Vector2(8,8);button.sprite.size=Vector2(44,44)
		var body=VBoxContainer.new();body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_left=64;body.offset_right=-24;body.offset_top=9;body.offset_bottom=-6
		button.add_child(body);body.add_child(text(branch.name,16,Color("f4e5c7")));body.add_child(text(branch.role,11))
		wire_tip(button)
		button.pressed.connect(func():
			if chosen_spec==id:return
			chosen_spec=id;choices=TalentTree3D.default_choices(id);rebuild()
			content.find_child("Branch_"+id,true,false).grab_focus())
	var guide=HBoxContainer.new();content.add_child(guide)
	var hint=text("Escolha um talento por nível",12,Color("e1c68f"));hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL;guide.add_child(hint)
	guide.add_child(text("Mouse ou teclado para ver detalhes",11,Color("899cac")))
	var body=HBoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",20);content.add_child(body)
	tree_area=Control.new();tree_area.name="TalentGraph";tree_area.custom_minimum_size.y=250 if compact else 300
	tree_area.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tree_area.size_flags_vertical=Control.SIZE_EXPAND_FILL
	tree_area.draw.connect(draw_tree);tree_area.resized.connect(layout_tree);body.add_child(tree_area)
	var tree=TalentTree3D.TREES[chosen_spec]
	for tier in 3:
		for option in 2:
			var node=tree.nodes[tier][option];var art=Icons.talent(chosen_spec,tier,option)
			var button=Tile.new();button.name="Tier%dChoice%d" % [tier,option]
			button.title=node[1];button.description=node[2];button.category="Nível %d • %s" % [tier+1,tree.name]
			button.detail="Substitui o ultimate" if tier==2 and option==1 and not tree.alternate.is_empty() else "Aprimora "+HeroCatalog3D.ability(art.skill).name
			button.art=art.texture;button.glyph=art.glyph;button.chosen=choices[tier]==option
			tree_area.add_child(button);node_buttons.append(button);wire_tip(button)
			button.pressed.connect(func():select_talent(tier,option))
	body.add_child(VSeparator.new())
	var loadout=VBoxContainer.new();loadout.custom_minimum_size.x=156;loadout.alignment=BoxContainer.ALIGNMENT_CENTER
	loadout.add_theme_constant_override("separation",12);body.add_child(loadout)
	var caption=text("SUAS HABILIDADES",11,Color("e1c68f"));caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;loadout.add_child(caption)
	skill_grid=GridContainer.new();skill_grid.name="Loadout";skill_grid.columns=2
	skill_grid.add_theme_constant_override("h_separation",12);skill_grid.add_theme_constant_override("v_separation",12)
	skill_grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;loadout.add_child(skill_grid)
	refresh_loadout()
	var note=text("Os talentos aprimoram\nsuas habilidades." if tree.alternate.is_empty() else "A última escolha pode\ntrocar seu ultimate.",11,Color("899cac"));note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;loadout.add_child(note)
	var footer=HBoxContainer.new();footer.add_theme_constant_override("separation",14);content.add_child(footer)
	var summary=text("3/3 talentos  •  Troca gratuita fora do combate",11);summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL;footer.add_child(summary)
	var apply=Button.new();apply.name="ApplyBuild";apply.text="Aplicar "+tree.name
	apply.pressed.connect(func():if arena.select_build({"spec":chosen_spec,"choices":choices.duplicate()}):hide())
	footer.add_child(apply)
	layout_tree()

func select_talent(tier: int,option: int) -> void:
	choices[tier]=option
	for index in node_buttons.size():node_buttons[index].set_chosen(choices[index/2]==index%2)
	if tier==2 or hero in ["Aurora","Charger","Lulu"]:refresh_loadout()
	tree_area.queue_redraw()
	if tip.visible and is_instance_valid(tip_tile):show_tip(tip_tile)

func refresh_loadout() -> void:
	for child in skill_grid.get_children():skill_grid.remove_child(child);child.queue_free()
	skill_buttons.clear()
	var keys=["1","2","3","R"]
	var ids=TalentTree3D.skills({"spec":chosen_spec,"choices":choices})
	for index in 4:
		var skill=TalentTree3D.build_ability({"spec":chosen_spec,"choices":choices},ids[index]);var button=Tile.new()
		button.name="SkillPreview"+keys[index];button.art=Icons.icon(ids[index]);button.key=keys[index]
		button.title=skill.name;button.description=skill.description;button.category="Habilidade • tecla "+keys[index]
		var timing="Canalização %.1f s" % skill.duration if ids[index]=="holy_communion" else ("Instantânea" if float(skill.cast)==0 else "Conjuração %.1f s" % skill.cast)
		button.detail="Recarga %.1f s • Custo %d %s\n%s" % [skill.cd,skill.mana,HeroCatalog3D.HEROES[hero].resource,timing]
		button.selectable=false;button.custom_minimum_size=Vector2(64,64)
		skill_grid.add_child(button);skill_buttons.append(button);wire_tip(button)

func layout_tree() -> void:
	if tree_area==null or node_buttons.size()!=6:return
	var side=68.0 if size.y<650 else 80.0
	var center=tree_area.size.x*0.54;var half_gap=minf(105,tree_area.size.x*0.21)
	for index in 6:
		var tier=index/2;var option=index%2
		var button=node_buttons[index]
		button.size=Vector2.ONE*side
		button.position=Vector2(center+(-half_gap if option==0 else half_gap)-side*0.5,12+tier*(tree_area.size.y-side-24)/2)
	tree_area.queue_redraw()
	if tip.visible and is_instance_valid(tip_tile):position_tip()

func draw_tree() -> void:
	if node_buttons.size()!=6:return
	var gold=Color("d5ac69");var muted=Color("334a60")
	var center=tree_area.size.x*0.54
	for tier in 3:
		var left=node_buttons[tier*2];var right=node_buttons[tier*2+1]
		var y=left.position.y+left.size.y*0.5
		tree_area.draw_dashed_line(Vector2(left.position.x+left.size.x+10,y),Vector2(right.position.x-10,y),muted,1,4,true)
		tree_area.draw_string(ThemeDB.fallback_font,Vector2(8,y+5),"0%d" % [tier+1],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("8c9faf"))
		if tier==2:continue
		var next=node_buttons[(tier+1)*2]
		var start=Vector2(center,left.position.y+left.size.y+3)
		var end=Vector2(center,next.position.y-3)
		var middle=(start.y+end.y)*0.5
		for option in 2:
			var node=node_buttons[tier*2+option]
			var from=Vector2(node.position.x+node.size.x*.5,start.y)
			var points=PackedVector2Array([from,Vector2(from.x,middle),Vector2(center,middle)])
			tree_area.draw_polyline(points,gold if choices[tier]==option else muted,2,true)
			var target=node_buttons[(tier+1)*2+option]
			var to=Vector2(target.position.x+target.size.x*.5,end.y)
			tree_area.draw_polyline(PackedVector2Array([Vector2(center,middle),Vector2(to.x,middle),to]),gold if choices[tier+1]==option else muted,2,true)
		tree_area.draw_circle(Vector2(center,middle),3.5,gold)

func build_tooltip() -> void:
	tip=PanelContainer.new();tip.name="TalentTooltip";tip.mouse_filter=Control.MOUSE_FILTER_IGNORE;tip.z_index=20
	tip.add_theme_stylebox_override("panel",box(Color("0b1524"),Color("c7a974"),1,16));add_child(tip)
	var body=VBoxContainer.new();body.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.add_theme_constant_override("separation",7);tip.add_child(body)
	tip_category=text("",11,Color("a4bad0"));body.add_child(tip_category)
	tip_title=text("",17,Color("ffe2a4"));body.add_child(tip_title)
	tip_body=text("",14,Color("eef2f6"));body.add_child(tip_body)
	tip_detail=text("",12,Color("9bb4cb"));body.add_child(tip_detail)
	tip_state=text("",11,Color("ebcd94"));body.add_child(tip_state)
	for label in [tip_category,tip_title,tip_body,tip_detail,tip_state]:
		label.custom_minimum_size.x=286;label.size.x=286;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tip.hide()

func wire_tip(button: Button) -> void:
	button.mouse_entered.connect(func():tip_tile=button;tip_timer.start())
	button.mouse_exited.connect(func():if tip_tile==button:hide_tip())
	button.focus_entered.connect(func():show_tip(button))
	button.focus_exited.connect(func():if tip_tile==button:hide_tip())

func show_tip(button: Button) -> void:
	if not visible or not is_instance_valid(button):return
	tip_timer.stop();tip_tile=button
	tip_title.text=button.title;tip_category.text=button.category;tip_body.text=button.description;tip_detail.text=button.detail
	tip_state.text=("Selecionado nesta build" if button.chosen else "Clique ou Enter para selecionar") if button.selectable else "Prévia da build • confirme em Aplicar"
	tip.show();tip.reset_size();position_tip()

func position_tip() -> void:
	var rect=tip_tile.get_global_rect()
	var point=Vector2(rect.end.x+14,rect.position.y-12)
	if point.x+tip.size.x>size.x-12:point.x=rect.position.x-tip.size.x-14
	tip.position=Vector2(clampf(point.x,12,maxf(12,size.x-tip.size.x-12)),clampf(point.y,12,maxf(12,size.y-tip.size.y-12)))

func hide_tip() -> void:
	if tip_timer!=null:tip_timer.stop()
	if tip!=null:tip.hide()
	tip_tile=null

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide();get_viewport().set_input_as_handled()
