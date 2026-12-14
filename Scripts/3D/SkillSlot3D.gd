extends Button

const Icons=preload("res://Scripts/3D/SkillIcons3D.gd")
var skill_id=""
var sprite: TextureRect
var key_label: Label
var key_panel: Panel
var caption: Label
var cost_label: Label
var cooldown_label: Label
var cooldown_cover: Control
var cooldown_fraction=0.0
var cooldown_remaining=0.0
var compact=false
var accent=Color("e3c18e")
var frame: StyleBoxFlat
var disabled_frame: StyleBoxFlat

func _ready() -> void:
	focus_mode=Control.FOCUS_NONE
	text=""
	frame=box(Color("101c2bef"),Color("5a6878"))
	add_theme_stylebox_override("normal",frame)
	var hover=box(Color("23364a"),Color("f0cb87"))
	add_theme_stylebox_override("hover",hover)
	add_theme_stylebox_override("pressed",box(Color("2c4253"),Color("f7deb0")))
	disabled_frame=box(Color("111b28e8"),Color("3c4a5a"))
	add_theme_stylebox_override("disabled",disabled_frame)
	sprite=TextureRect.new()
	sprite.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(sprite)
	cooldown_cover=Control.new()
	cooldown_cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(cooldown_cover)
	cooldown_cover.draw.connect(draw_cooldown)
	cooldown_label=label(20)
	key_panel=Panel.new()
	key_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var key_style=box(Color("07111bea"),Color("bda374"))
	key_style.set_corner_radius_all(3)
	key_panel.add_theme_stylebox_override("panel",key_style)
	add_child(key_panel)
	key_label=label(13)
	key_label.add_theme_color_override("font_color",Color("ffe1ad"))
	caption=label(12)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.max_lines_visible=2
	cost_label=label(11)
	resized.connect(arrange)
	set_compact(false)

func box(background: Color, border: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.bg_color=background
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(0)
	return style

func label(font_size: int) -> Label:
	var result=Label.new()
	result.mouse_filter=Control.MOUSE_FILTER_IGNORE
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size",font_size)
	result.add_theme_color_override("font_color",Color("edf1f4"))
	result.add_theme_color_override("font_outline_color",Color("071018"))
	result.add_theme_constant_override("outline_size",3)
	result.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(result)
	return result

func set_compact(value: bool) -> void:
	compact=value
	custom_minimum_size=Vector2(104,126) if compact else Vector2(112,134)
	arrange()

func arrange() -> void:
	if not sprite:return
	var edge=56.0 if compact else 64.0
	var point=Vector2((size.x-edge)*.5,8)
	sprite.position=point;sprite.size=Vector2.ONE*edge
	cooldown_cover.position=point;cooldown_cover.size=sprite.size
	cooldown_label.position=point+Vector2(0,edge*.5-13)
	cooldown_label.size=Vector2(edge,26)
	key_panel.position=point+Vector2(1,1);key_panel.size=Vector2(28 if key_label.text=="DIR" else 21,20)
	key_label.position=key_panel.position;key_label.size=key_panel.size
	key_label.add_theme_font_size_override("font_size",10 if key_label.text=="DIR" else 13)
	caption.position=Vector2(4,edge+12);caption.size=Vector2(size.x-8,34)
	cost_label.position=Vector2(3,edge+50);cost_label.size=Vector2(size.x-6,14)
	cooldown_cover.queue_redraw()

func bind(id: String, title: String, hotkey: String, artwork: Texture2D, color_: Color) -> void:
	if skill_id==id and caption.text==title and key_label.text==hotkey and sprite.texture==artwork and accent==color_:
		return
	skill_id=id
	caption.text=title
	key_label.text=hotkey
	sprite.texture=artwork
	accent=color_
	arrange()

func state(available: bool, remaining: float, duration: float, cost: String, insufficient: bool = false, selected: bool = false) -> void:
	var previous_fraction = cooldown_fraction
	disabled=not available
	cooldown_remaining=maxf(0,remaining)
	cooldown_fraction=clampf(remaining/maxf(.001,duration),0,1)
	cooldown_cover.visible=remaining>0
	cooldown_label.visible=remaining>0
	cooldown_label.text=("%.1fs" % maxf(.1,ceilf(remaining*10)/10) if remaining<=3 else "%ds" % ceili(remaining)) if remaining>0 else ""
	cost_label.text=cost
	cost_label.modulate=Color("f1a092") if insufficient else Color("b8cad5")
	sprite.self_modulate=Color.WHITE if available else Color("929ba6")
	frame.border_color=Color("90dcc6") if selected else accent.darkened(.35)
	disabled_frame.border_color=Color("7dc8df") if selected else Color("3c4a5a")
	if previous_fraction != cooldown_fraction:cooldown_cover.queue_redraw()

func draw_cooldown() -> void:
	if cooldown_fraction<=0 or cooldown_cover.size.x<=0:return
	if cooldown_fraction>=.999:
		cooldown_cover.draw_rect(Rect2(Vector2.ZERO,cooldown_cover.size),Color("07101fc7"))
		return
	var center=cooldown_cover.size*.5
	var points=PackedVector2Array([center])
	var segments=ceili(cooldown_fraction*64)
	for index in range(segments+1):
		var angle=-PI*.5+minf(float(index)/64,cooldown_fraction)*TAU
		var direction=Vector2(cos(angle),sin(angle))
		points.append(center+direction*(center.x/maxf(absf(direction.x),absf(direction.y))))
	cooldown_cover.draw_colored_polygon(points,Color("07101fc7"))
