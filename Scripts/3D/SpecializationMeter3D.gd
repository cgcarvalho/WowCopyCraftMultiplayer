extends Control
var actor
var title: Label
var hint: Label
var amount = 0
var cap = 3
var tint = Color("ae8af0")
var highlighted = false
var signature: Array = []

func _ready() -> void:
	custom_minimum_size = Vector2(300,55)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title = Label.new(); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title.add_theme_font_size_override("font_size",15); add_child(title)
	hint = Label.new(); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.add_theme_font_size_override("font_size",12); add_child(hint)

func refresh(value) -> void:
	actor = value
	visible = actor != null and actor.alive()
	if not visible: return
	var spec: String = actor.build.get("spec","")
	var definitions = {"virtuoso":["Harmonia","harmony",3],"maestro":["Harmonia","harmony",3],"affliction":["Tormento","torment",6],"destruction":["Ruína","ruin",3],"duelist":["Cadência","cadence",3],"blood":["Sangramentos","",5],"guardian":["Bloqueios","blocks",3],"precision":["Mira","aim",3],"pack":["Vínculos","bond",5],"storm":["Cargas","charge",4],"artillery":["Calor","heat",100]}
	var data: Array = definitions.get(spec,[HeroCatalog3D.HEROES[actor.hero_id].resource,"",int(HeroCatalog3D.HEROES[actor.hero_id].cap)])
	cap = int(data[2]); amount = actor.fury
	if actor.kit != null:
		if not str(data[1]).is_empty() and actor.kit.has_method("count"): amount = actor.kit.count(data[1])
		if spec == "blood": amount = actor.kit.dots.size()
		if spec == "frost" or actor.hero_id == "Gandalfalo" and spec.is_empty(): data = ["Cristais de Gelo","",3]; amount = int(actor.kit.get("crystals")); cap = 3
	highlighted = false
	var cue = ""
	if actor.kit != null and actor.kit.get("buffs") is Dictionary:
		var buffs: Dictionary = actor.kit.get("buffs")
		if buffs.has("haunt_proc"): cue = "ASSOMBRAR INSTANTÂNEO"; highlighted = true
		elif buffs.has("grace_proc"): cue = "LUZ INSTANTÂNEA"; highlighted = true
	if cue.is_empty() and amount>=cap and cap<=6: cue = "CARGAS COMPLETAS"; highlighted = true
	var next_signature = [data[0],amount,cap,cue,actor.hero_id]
	if signature == next_signature: return
	signature = next_signature
	tint = Color(HeroCatalog3D.HEROES[actor.hero_id].color)
	title.text = "%s  %d/%d" % [data[0],amount,cap]
	hint.text = cue
	hint.modulate = Color("ffe6a6")
	queue_redraw()

func _draw() -> void:
	if title == null: return
	title.position = Vector2.ZERO; title.size = Vector2(size.x,22)
	hint.position = Vector2(0,35); hint.size = Vector2(size.x,18)
	var segments = mini(cap,10)
	var width = minf(size.x-20,240)
	var left = (size.x-width)*.5
	for index in segments:
		var fraction = clampf(float(amount)/maxi(1,cap)*segments-index,0,1)
		var rect = Rect2(left+index*width/segments,25,width/segments-4,6)
		draw_style_box(make_style(Color("15202cee")),rect)
		if fraction>0:
			rect.size.x *= fraction
			draw_style_box(make_style(Color("ffe3a0") if highlighted else tint),rect)

func make_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new(); style.bg_color = color; style.set_corner_radius_all(2); return style
