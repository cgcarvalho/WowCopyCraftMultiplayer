extends RefCounted

static func box(fill: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill; style.border_color = border; style.set_border_width_all(1); style.set_corner_radius_all(radius)
	style.content_margin_left = 12; style.content_margin_right = 12; style.content_margin_top = 6; style.content_margin_bottom = 6
	return style

static func create() -> Theme:
	var theme = Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color","Label",Color("e8e8e5"))
	theme.set_color("font_color","Button",Color("e5e5df"))
	theme.set_color("font_disabled_color","Button",Color("83909a"))
	theme.set_stylebox("normal","Button",box(Color("172432e8"),Color("51616d")))
	theme.set_stylebox("hover","Button",box(Color("2b3844f5"),Color("d9bb7c")))
	theme.set_stylebox("pressed","Button",box(Color("343b3ff5"),Color("efcc83")))
	theme.set_stylebox("disabled","Button",box(Color("14212ad9"),Color("34434d")))
	var focus = box(Color.TRANSPARENT,Color("ffe5a6")); focus.set_border_width_all(2)
	theme.set_stylebox("focus","Button",focus)
	theme.set_type_variation("PrimaryAction","Button")
	theme.set_stylebox("normal","PrimaryAction",box(Color("c6a163"),Color("f2d7a0")))
	theme.set_stylebox("hover","PrimaryAction",box(Color("e3bd7a"),Color("fff0c5")))
	theme.set_stylebox("pressed","PrimaryAction",box(Color("a7844e"),Color("ebd09c")))
	theme.set_color("font_color","PrimaryAction",Color("17202b"))
	theme.set_color("font_hover_color","PrimaryAction",Color("17202b"))
	theme.set_color("font_pressed_color","PrimaryAction",Color("17202b"))
	theme.set_color("font_focus_color","PrimaryAction",Color("17202b"))
	theme.set_type_variation("ModeCard","Button")
	theme.set_stylebox("pressed","ModeCard",box(Color("344049f5"),Color("e8c382")))
	theme.set_constant("icon_max_width","ModeCard",25)
	theme.set_constant("h_separation","ModeCard",8)
	theme.set_type_variation("HeroBadge","Button")
	for state in ["normal","hover","pressed","disabled"]:
		var badge = theme.get_stylebox(state,"Button").duplicate()
		badge.content_margin_left=4; badge.content_margin_right=4; badge.content_margin_top=4; badge.content_margin_bottom=4
		theme.set_stylebox(state,"HeroBadge",badge)
	theme.set_stylebox("normal","LineEdit",box(Color("0b1722ee"),Color("657684")))
	theme.set_stylebox("focus","LineEdit",focus)
	theme.set_color("font_color","LineEdit",Color("f4eee2"))
	theme.set_stylebox("panel","PanelContainer",box(Color("0d1a27e8"),Color("52616b"),12))
	theme.set_constant("outline_size","Label",1)
	theme.set_color("font_outline_color","Label",Color("0a121bcc"))
	return theme

static func heading() -> SystemFont:
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Georgia","Noto Serif","DejaVu Serif"])
	font.font_weight = 600
	return font
