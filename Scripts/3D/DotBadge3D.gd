extends Control

const Status = preload("res://Scripts/3D/DotStatus3D.gd")
var icon: TextureRect
var moon: Label
var timer: Label
var owner_tag: Label
var stacks: Label
var frame: StyleBoxFlat
var effect: Dictionary = {}
var signature: Array = []

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(42,40)
	frame=StyleBoxFlat.new()
	frame.bg_color=Color("0a1220ed")
	frame.set_corner_radius_all(4)
	frame.set_border_width_all(1)
	icon=TextureRect.new()
	icon.position=Vector2(9,2)
	icon.size=Vector2(24,24)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	moon=label(23,Vector2(3,0),Vector2(36,27))
	moon.text="☾"
	timer=label(12,Vector2(1,24),Vector2(40,16))
	owner_tag=label(9,Vector2(24,0),Vector2(18,13))
	stacks=label(10,Vector2(0,10),Vector2(19,14))

func label(font_size: int, point: Vector2, dimensions: Vector2) -> Label:
	var result=Label.new()
	result.position=point;result.size=dimensions
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	result.mouse_filter=Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size",font_size)
	result.add_theme_color_override("font_outline_color",Color("071018"))
	result.add_theme_constant_override("outline_size",3)
	add_child(result)
	return result

func update_effect(value: Dictionary) -> void:
	effect=value
	var next=[effect.icon,effect.color,Status.timer_text(effect.remaining),effect.remaining<=3,effect.duplicate_source,effect.own,effect.get("stacks",1)]
	if signature==next:return
	signature=next
	icon.texture=effect.icon
	icon.visible=effect.icon!=null
	moon.visible=not icon.visible
	moon.modulate=effect.color
	timer.text=Status.timer_text(effect.remaining)
	var tint=Color("ffc886") if effect.remaining<=3 else Color.WHITE
	timer.modulate=tint
	owner_tag.visible=effect.duplicate_source
	owner_tag.text="EU" if effect.own else "AL"
	owner_tag.modulate=Color("f5ce83") if effect.own else Color("9bd8ef")
	stacks.visible=int(effect.get("stacks",1))>1
	stacks.text="×%d" % int(effect.get("stacks",1))
	frame.border_color=tint if effect.remaining<=3 else (Color("f5ce83") if effect.own else effect.color.darkened(.25))
	queue_redraw()

func _draw() -> void:
	if frame:draw_style_box(frame,Rect2(Vector2.ZERO,size))
