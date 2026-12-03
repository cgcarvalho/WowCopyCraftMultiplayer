extends Control

const Icons = preload("res://Scripts/3D/SkillIcons3D.gd")

var icon: TextureRect
var name_label: Label
var time_label: Label
var skill_id = ""
var duration = 0.0
var remaining = 0.0
var ratio = 0.0
var accent = Color.WHITE
var compact = false
var caster_instance = 0
var round_token = -1
var authoritative_remaining = -1.0
var frame_style: StyleBoxFlat
var track_style: StyleBoxFlat
var fill_style: StyleBoxFlat

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_style = StyleBoxFlat.new()
	frame_style.bg_color = Color("0c1828f5")
	frame_style.border_color = Color("ad8d58")
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(5)
	track_style = StyleBoxFlat.new()
	track_style.bg_color = Color("30394b")
	track_style.set_corner_radius_all(3)
	fill_style = StyleBoxFlat.new()
	fill_style.set_corner_radius_all(3)
	icon = TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(icon)
	name_label = make_label()
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	time_label = make_label()
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	resized.connect(arrange)
	set_compact(false)
	clear()

func make_label() -> Label:
	var control = Label.new()
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.add_theme_color_override("font_color",Color("f4edde"))
	control.add_theme_color_override("font_outline_color",Color("071018"))
	control.add_theme_constant_override("outline_size",2)
	add_child(control)
	return control

func set_compact(value: bool) -> void:
	compact = value
	custom_minimum_size = Vector2(190,50) if compact else Vector2(240,56)
	if not name_label:return
	name_label.add_theme_font_size_override("font_size",12 if compact else 14)
	time_label.add_theme_font_size_override("font_size",12 if compact else 13)
	arrange()

func arrange() -> void:
	if not icon:return
	var edge = 26 if compact else 30
	icon.position = Vector2(9,7)
	icon.size = Vector2(edge,edge)
	var left = 9+edge+8
	name_label.position = Vector2(left,7)
	name_label.size = Vector2(maxf(0,size.x-left-58),22)
	time_label.position = Vector2(size.x-55,7)
	time_label.size = Vector2(46,22)
	queue_redraw()

func clear() -> void:
	hide()
	skill_id = ""
	duration = 0
	remaining = 0
	ratio = 0
	caster_instance = 0
	round_token = -1
	authoritative_remaining = -1
	if icon:
		icon.texture = null
		name_label.text = ""
		time_label.text = ""

func refresh(actor, delta: float, active: bool) -> void:
	if not active or not is_instance_valid(actor) or not actor.alive() or actor.kit == null:
		clear()
		return
	var id: String = actor.kit.cast_id
	var skill = actor.ability(id)
	var total = float(skill.get("channel",skill.get("cast",0)))
	# Instant abilities and procs never create an authoritative cast_id.
	if id.is_empty() or total<=0 or actor.kit.cast_remaining<=0:
		clear()
		return
	var next_remaining = clampf(actor.kit.cast_remaining,0,total)
	var new_cast = id!=skill_id or caster_instance!=actor.get_instance_id() or round_token!=actor.arena.round_id or next_remaining>authoritative_remaining+.1
	if new_cast or not is_equal_approx(next_remaining,authoritative_remaining):
		remaining = next_remaining
	elif not actor.multiplayer.is_server():
		# Smooth presentation between snapshots without changing gameplay state.
		remaining = maxf(0,remaining-maxf(0,delta))
	skill_id = id
	duration = total
	caster_instance = actor.get_instance_id()
	round_token = actor.arena.round_id
	authoritative_remaining = next_remaining
	# Only a server snapshot can finish a cast; a late packet cannot fake success.
	ratio = clampf(1.0-remaining/duration,0,.995)
	if skill.has("channel"):ratio=clampf(remaining/duration,0,1)
	accent = Color(HeroCatalog3D.HEROES[actor.hero_id].color)
	fill_style.bg_color = accent
	icon.texture = Icons.icon(id)
	name_label.text = skill.name
	time_label.text = ("%.1f s" % maxf(.1,ceilf(remaining*10)/10)).replace(".",",")
	show()
	queue_redraw()

func _draw() -> void:
	if not frame_style:return
	draw_style_box(frame_style,Rect2(Vector2.ZERO,size))
	var track = Rect2(Vector2(9,size.y-13),Vector2(maxf(0,size.x-18),6))
	draw_style_box(track_style,track)
	if ratio>0:
		track.size.x *= ratio
		draw_style_box(fill_style,track)
