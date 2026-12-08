extends HBoxContainer

signal skin_selected(id: String)

var hero = ""
var selected = SkinCatalog3D.ORIGINAL
var options: Array = []
var picker: OptionButton
var previous: Button
var next: Button

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var caption = Label.new()
	caption.text = "VISUAL"
	caption.add_theme_font_size_override("font_size", 12)
	caption.add_theme_color_override("font_color", Color("cbb899"))
	add_child(caption)
	previous = Button.new()
	previous.name = "PreviousSkin"
	previous.text = "‹"
	previous.tooltip_text = "Roupa anterior"
	previous.pressed.connect(func(): cycle(-1))
	add_child(previous)
	picker = OptionButton.new()
	picker.name = "SkinChoice"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.add_theme_font_size_override("font_size", 14)
	picker.custom_minimum_size.y = 36
	picker.item_selected.connect(func(index: int): skin_selected.emit(options[index]))
	add_child(picker)
	next = Button.new()
	next.name = "NextSkin"
	next.text = "›"
	next.tooltip_text = "Próxima roupa"
	next.pressed.connect(func(): cycle(1))
	add_child(next)

func refresh(hero_id: String, skin_id: String, enabled: bool) -> void:
	if picker == null:
		return
	if hero != hero_id:
		hero = hero_id
		options = SkinCatalog3D.choices(hero)
		picker.clear()
		for id in options:
			var data = SkinCatalog3D.definition(hero, id)
			picker.add_item(data.name)
			picker.set_item_tooltip(picker.item_count - 1, data.description)
	visible = options.size() > 1
	selected = SkinCatalog3D.normalize(hero, skin_id)
	for index in options.size():
		picker.set_item_disabled(index, not SkinCatalog3D.available(hero, options[index]))
	picker.select(options.find(selected))
	picker.tooltip_text = SkinCatalog3D.definition(hero, selected).description + "\nVisual cosmético: mantém as habilidades e os atributos."
	picker.disabled = not enabled
	previous.disabled = not enabled
	next.disabled = not enabled

func cycle(direction: int) -> void:
	if picker == null or picker.disabled or options.is_empty():
		return
	var index = options.find(selected)
	for step in range(1, options.size() + 1):
		var candidate: String = options[posmod(index + direction * step, options.size())]
		if SkinCatalog3D.available(hero, candidate):
			skin_selected.emit(candidate)
			return
