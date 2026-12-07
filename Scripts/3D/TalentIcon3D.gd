extends Button

# Shared icon tile for talents and the resulting four-slot loadout.
var art: Texture2D
var title = ""
var description = ""
var category = ""
var detail = ""
var glyph = ""
var key = ""
var chosen = false
var selectable = true
var sprite: TextureRect
var badges: Control

func _ready() -> void:
	text=""
	focus_mode=Control.FOCUS_ALL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if selectable else Control.CURSOR_HELP
	sprite=TextureRect.new();sprite.texture=art
	sprite.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite.offset_left=6;sprite.offset_top=6;sprite.offset_right=-6;sprite.offset_bottom=-6
	add_child(sprite)
	if not key.is_empty():
		var cap=Label.new();cap.text=key;cap.mouse_filter=Control.MOUSE_FILTER_IGNORE
		cap.add_theme_font_size_override("font_size",12)
		cap.add_theme_color_override("font_color",Color("fff0cd"))
		cap.add_theme_constant_override("outline_size",5)
		cap.add_theme_color_override("font_outline_color",Color("08101d"))
		cap.position=Vector2(7,4);add_child(cap)
	badges=Control.new();badges.mouse_filter=Control.MOUSE_FILTER_IGNORE
	badges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badges.draw.connect(draw_badges);add_child(badges)
	set_chosen(chosen)

func frame(background: Color,border: Color,width: int) -> StyleBoxFlat:
	var result=StyleBoxFlat.new();result.bg_color=background;result.border_color=border
	result.set_border_width_all(width);result.set_corner_radius_all(9)
	result.shadow_color=Color(0.93,0.72,0.36,0.18 if chosen else 0.0);result.shadow_size=8
	return result

func set_chosen(value: bool) -> void:
	chosen=value
	add_theme_stylebox_override("normal",frame(Color("152432"),Color("e8be73") if chosen else Color("526578"),3 if chosen else 1))
	add_theme_stylebox_override("hover",frame(Color("293e50"),Color("ffe2a0"),2))
	add_theme_stylebox_override("pressed",frame(Color("344d60"),Color("fff0c7"),3))
	var focus=frame(Color(0,0,0,0),Color("fff4cc"),2)
	focus.expand_margin_left=4;focus.expand_margin_right=4;focus.expand_margin_top=4;focus.expand_margin_bottom=4
	add_theme_stylebox_override("focus",focus)
	if sprite!=null:sprite.modulate=Color.WHITE if chosen or not selectable else Color(0.82,0.85,0.9)
	queue_redraw()
	if badges!=null:badges.queue_redraw()

func draw_badges() -> void:
	if not glyph.is_empty():
		var center=Vector2(size.x-10,10)
		badges.draw_circle(center,11,Color("0c1724"));badges.draw_arc(center,10,0,TAU,24,Color("d2b980"),1.2,true)
		draw_glyph(center)
	if selectable and chosen:
		var center=Vector2(size.x-9,size.y-9)
		badges.draw_circle(center,11,Color("edc77e"))
		badges.draw_polyline(PackedVector2Array([center+Vector2(-5,0),center+Vector2(-1,4),center+Vector2(6,-4)]),Color("142231"),2.5,true)

func draw_glyph(center: Vector2) -> void:
	var ink=Color("f4db9f")
	match glyph:
		"clock":
			badges.draw_arc(center,5.5,0,TAU,20,ink,1.5,true)
			badges.draw_polyline(PackedVector2Array([center+Vector2(0,-4),center,center+Vector2(3,2)]),ink,1.5,true)
		"heal":
			badges.draw_line(center+Vector2(-5,0),center+Vector2(5,0),ink,3,true)
			badges.draw_line(center+Vector2(0,-5),center+Vector2(0,5),ink,3,true)
		"guard":
			badges.draw_polyline(PackedVector2Array([center+Vector2(-5,-5),center+Vector2(5,-5),center+Vector2(4,2),center+Vector2(0,6),center+Vector2(-4,2),center+Vector2(-5,-5)]),ink,1.6,true)
		"spread":
			for end in [Vector2(-5,-4),Vector2(5,-4),Vector2(0,5)]:
				badges.draw_line(center,center+end,ink,1.5,true);badges.draw_circle(center+end,2,ink)
		"speed":
			badges.draw_polyline(PackedVector2Array([center+Vector2(2,-6),center+Vector2(-4,1),center+Vector2(1,1),center+Vector2(-2,6),center+Vector2(5,-1),center+Vector2(0,-1)]),ink,2,true)
		"ultimate":
			badges.draw_polyline(PackedVector2Array([center+Vector2(0,-6),center+Vector2(5,0),center+Vector2(0,6),center+Vector2(-5,0),center+Vector2(0,-6)]),ink,2,true)
		_:
			badges.draw_line(center+Vector2(-4,5),center+Vector2(4,-5),ink,2.5,true)
			badges.draw_line(center+Vector2(-4,0),center+Vector2(1,4),ink,1.5,true)
