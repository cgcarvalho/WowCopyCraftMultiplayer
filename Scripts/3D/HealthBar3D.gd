extends Control

const SELF_COLOR = Color("63ce96")
const ALLY_COLOR = Color("71c9e6")
const ENEMY_COLOR = Color("df6b73")
const SHIELD_COLOR = Color("91d9ff")
var name_label: Label
var value_label: Label
var shield_label: Label
var connector: Line2D
var hp_ratio = 1.0
var trail_ratio = 1.0
var shield_ratio = 0.0
var damage_hold = 0.0
var maximum = -1
var previous_hp = -1
var color = SELF_COLOR
var highlighted = false
var round_token = -1
var frame_style: StyleBoxFlat
var fill_style: StyleBoxFlat
var trail_style: StyleBoxFlat
var dot_effects: Array = []
var dot_badges: Dictionary = {}
var effects_height = 0.0
var bar_y = 20.0
var vitals_signature: Array = []
var effect_keys: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(152,40)
	frame_style = style(Color("08121bed"),Color("516375"))
	fill_style = style(color)
	trail_style = style(Color("d7b785"))
	connector = Line2D.new()
	connector.width = 1
	connector.default_color = Color("bccad078")
	connector.z_index = -1
	connector.hide()
	add_child(connector)
	name_label = make_label(13)
	value_label = make_label(12)
	shield_label = make_label(11)
	shield_label.add_theme_color_override("font_color",SHIELD_COLOR)
	resized.connect(arrange)
	arrange()

func style(background: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var result = StyleBoxFlat.new()
	result.bg_color = background
	result.border_color = border
	result.set_border_width_all(1 if border.a>0 else 0)
	result.set_corner_radius_all(4)
	return result

func make_label(font_size: int) -> Label:
	var result = Label.new()
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size",font_size)
	result.add_theme_color_override("font_color",Color("f1f4f5"))
	result.add_theme_color_override("font_outline_color",Color("071018"))
	result.add_theme_constant_override("outline_size",3)
	result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(result)
	return result

func arrange() -> void:
	if not name_label:return
	var columns=maxi(1,floori((maxf(size.x,custom_minimum_size.x)+4)/46))
	var rows=ceili(float(dot_effects.size())/columns)
	effects_height=rows*44
	bar_y=20+effects_height
	for index in dot_effects.size():
		var row=index/columns
		var count=mini(columns,dot_effects.size()-row*columns)
		var left=(size.x-(count*46-4))*.5
		dot_badges[dot_effects[index].key].position=Vector2(left+(index%columns)*46,20+row*44)
	custom_minimum_size.y=40+effects_height+(19 if shield_label.visible else 0)
	name_label.position = Vector2.ZERO
	name_label.size = Vector2(size.x,18)
	value_label.position = Vector2(2,bar_y)
	value_label.size = Vector2(size.x-4,18)
	shield_label.position = Vector2(0,bar_y+24)
	shield_label.size = Vector2(size.x,14)
	queue_redraw()

func set_actor(actor: Node3D, title: String = "", reset: bool = false, effects = null) -> void:
	var local = not actor.enemy and actor.actor_id == actor.multiplayer.get_unique_id()
	var living = actor.alive()
	var caption = title
	if caption.is_empty():
		caption = ("Gladiador de Bronze" if actor.enemy_kind=="gladiator" else BossCatalog3D.definition(actor.enemy_kind).name) if actor.enemy else HeroCatalog3D.HEROES[actor.hero_id].name + (" • Você" if local else " • Aliado")
	if not living:caption += " • Caído"
	var next_color = ENEMY_COLOR if actor.enemy else (SELF_COLOR if local else ALLY_COLOR)
	if not living:next_color = Color("75818c")
	elif not actor.enemy and float(actor.hp)/maxi(1,actor.max_hp) <= .25:next_color = Color("ef936e")
	var token = actor.arena.round_id
	set_effects(preload("res://Scripts/3D/DotStatus3D.gd").for_actor(actor) if effects==null else effects)
	set_vitals(actor.hp,actor.max_hp,actor.shield+actor.aux_shield if living else 0,caption,next_color,actor.arena.local_target==actor.actor_id,reset or token!=round_token or not living)
	round_token = token

func set_vitals(health: int, capacity: int, protection: int, caption: String, accent: Color, selected: bool, reset: bool = false) -> void:
	var next = [health,capacity,protection,caption,accent,selected]
	if not reset and vitals_signature == next:return
	vitals_signature = next
	var shield_changed = shield_label.visible != (protection>0)
	var limit = maxi(0,capacity)
	var current = clampi(health,0,limit)
	var ratio = float(current)/maxi(1,limit)
	if reset or maximum!=limit or previous_hp<0 or current>previous_hp:
		trail_ratio = ratio
		damage_hold = 0
	elif current<previous_hp:
		trail_ratio = maxf(trail_ratio,hp_ratio)
		damage_hold = .24
	maximum = limit
	previous_hp = current
	hp_ratio = ratio
	shield_ratio = clampf(float(maxi(0,protection))/maxi(1,limit),0,1)
	color = accent
	highlighted = selected
	name_label.text = caption
	value_label.text = "%d / %d" % [current,limit]
	shield_label.text = "Escudo +%d" % protection if protection>0 else ""
	shield_label.visible = protection>0
	frame_style.border_color = Color("f5ce83") if highlighted else Color("516375")
	fill_style.bg_color = color
	if shield_changed:arrange()
	else:queue_redraw()

func set_effects(effects: Array) -> void:
	dot_effects=effects
	var keys: Array = []
	for effect in effects:
		keys.append(effect.key)
		if not dot_badges.has(effect.key):
			var badge=preload("res://Scripts/3D/DotBadge3D.gd").new()
			add_child(badge)
			dot_badges[effect.key]=badge
		dot_badges[effect.key].update_effect(effect)
	for key in dot_badges.keys():
		if not keys.has(key):
			dot_badges[key].hide()
			dot_badges[key].queue_free()
			dot_badges.erase(key)
	if keys != effect_keys:
		effect_keys = keys
		arrange()

func advance(delta: float) -> void:
	var previous = trail_ratio
	damage_hold = maxf(0,damage_hold-delta)
	if damage_hold<=0:trail_ratio = move_toward(trail_ratio,hp_ratio,delta*1.4)
	if previous != trail_ratio:queue_redraw()

func _draw() -> void:
	if not frame_style:return
	var frame = Rect2(Vector2(0,bar_y),Vector2(size.x,18))
	draw_style_box(frame_style,frame)
	var inside = Rect2(frame.position+Vector2(2,2),frame.size-Vector2(4,4))
	if trail_ratio>hp_ratio+.002:draw_style_box(trail_style,Rect2(inside.position,Vector2(inside.size.x*trail_ratio,inside.size.y)))
	if hp_ratio>0:draw_style_box(fill_style,Rect2(inside.position,Vector2(inside.size.x*hp_ratio,inside.size.y)))
	if shield_ratio>0:
		draw_rect(Rect2(Vector2(2,bar_y+20),Vector2(size.x-4,3)),Color("102638"))
		draw_rect(Rect2(Vector2(2,bar_y+20),Vector2((size.x-4)*shield_ratio,3)),SHIELD_COLOR)
