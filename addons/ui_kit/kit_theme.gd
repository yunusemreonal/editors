@tool
## Built-in themes and turning them into a Godot theme that can be saved.
## The theme is written to res://ui/theme.tres and put on the topmost node of the interface.
extends RefCounted

const FILE := "res://ui/theme.tres"
const FRAMES := "res://addons/ui_kit/frames/"
## Sizes were written for a width of 1920; this ratio looks good at Godot's default width of 1152.
const SCALE := 0.72
const META := "ui_kit"
## Goes up when the theme builder changes; an old theme file is rebuilt when the editor opens.
const VERSION := 2

const Lists = preload("theme_lists.gd")


## A color, number... of a theme; what the lists say if the theme does not.
static func value(look: Dictionary, key: String) -> Variant:
	if look.has(key):
		return look[key]
	match key:
		"letters":
			# Themes made before there were several kinds of letters.
			return "serif" if look.get("serif", true) else "plain"
		"font":
			return ""
	for list: Dictionary in [Lists.COLORS, Lists.NUMBERS]:
		if MadeLists.has(list, key):
			return MadeLists.value(list, key, "start")
		if list["first"].has(key):
			return list["first"][key]["start"]
	return Color.WHITE


## The settings of a ready-made theme.
static func ready_look(key: String) -> Dictionary:
	var look := MadeLists.record(Lists.THEMES, key).duplicate(true)
	look.erase("name")
	return look


## A color by its name in the lists of styles. own: used for "".
static func paint(look: Dictionary, name: String, own := Color.WHITE) -> Color:
	match name:
		"":
			return own
		"well":
			return well(look)
		"on_accent":
			return Color("#1b1f24") if (value(look, "accent") as Color).get_luminance() > 0.5 else Color.WHITE
	return value(look, name)


static func shaded(color: Color, percent: float) -> Color:
	return color.lightened(percent / 100.0) if percent > 0.0 else color.darkened(-percent / 100.0)


## Size of one art pixel on screen; 0 turns the pixel look off.
static func dot(look: Dictionary) -> int:
	var art: float = value(look, "pixel")
	return 0 if art <= 0.0 else maxi(1, roundi(art * SCALE))


static func _px(number: float) -> int:
	return roundi(number * SCALE)


## The saved theme; null if none.
static func saved() -> Theme:
	return load(FILE) as Theme if ResourceLoader.exists(FILE) else null


## Which settings the theme was made with.
static func look_of(theme: Theme) -> Dictionary:
	if theme and theme.has_meta(META):
		return theme.get_meta(META).duplicate(true)
	return ready_look(MadeLists.records(Lists.THEMES).keys()[0])


## Rebuilds and saves the theme. If the file is already open the same object is updated and everything in the scene changes at once.
static func save(look: Dictionary) -> Theme:
	var theme := saved()
	if theme == null:
		DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
		theme = Theme.new()
	fill(theme, look)
	theme.take_over_path(FILE)
	ResourceSaver.save(theme, FILE)
	return theme


# --- Boxes --------------------------------------------------------------------


static func box(look: Dictionary, color: Color, edge: Color, margin := 0.0, width := -1.0, round_it := true) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	var line: float = value(look, "edge_width") if width < 0.0 else width
	style.set_border_width_all(0 if line <= 0.0 else maxi(1, _px(line)))
	style.set_corner_radius_all(_px(value(look, "round")) if round_it else 0)
	style.set_content_margin_all(_px(margin))
	var size := dot(look)
	if size > 0:
		style.anti_aliasing = false
		style.set_corner_radius_all(0)
		style.set_border_width_all(0 if line <= 0.0 else maxi(1, roundi(line / value(look, "pixel"))) * size)
	return style


## A frame made from your own picture that stretches without distorting the corners. Pixel pictures are enlarged by a whole factor.
static func skin_box(look: Dictionary, part: String, tint := Color.WHITE, margin := -1.0) -> StyleBoxTexture:
	var skin: Variant = look.get("skins", {}).get(part)
	if not skin is Dictionary:
		return null
	var image := picture(skin.get("file", ""))
	if image == null:
		return null
	# Drawings are small; they grow by the pixel size in a pixel theme and by two in the others.
	var factor := dot(look) if dot(look) > 0 else maxi(1, _px(3))
	image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(image)
	style.modulate_color = tint
	var cut: Array = skin.get("cut", [2, 2, 2, 2])
	for i in 4:
		var side: Side = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM][i]
		style.set_texture_margin(side, cut[i] * factor)
		style.set_content_margin(side, maxf(cut[i] * factor, _px(margin)) if margin >= 0.0 else cut[i] * factor)
	return style


## Opens a picture file; also reads new files that are not imported yet.
static func picture(file: String) -> Image:
	if file.is_empty():
		return null
	var image: Image
	if file.get_extension() == "png" and FileAccess.file_exists(file):
		image = Image.load_from_file(ProjectSettings.globalize_path(file))
	elif ResourceLoader.exists(file):
		var texture := load(file) as Texture2D
		image = texture.get_image() if texture else null
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


static func well(look: Dictionary) -> Color:
	var back: Color = value(look, "back")
	return back.darkened(value(look, "sink") / 100.0 * (0.25 if back.get_luminance() > 0.4 else 1.0))


## How wide the line around a style is, before it is made smaller for the screen.
static func _line(look: Dictionary, list: Dictionary, key: String) -> float:
	match MadeLists.value(list, key, "line_how"):
		"exact":
			return MadeLists.value(list, key, "line")
		"thin":
			return minf(value(look, "edge_width"), 2.0)
	return value(look, "edge_width")


## The box of a style of panel.
static func panel_box(look: Dictionary, key: String) -> StyleBox:
	var from := func(column: String) -> Variant: return MadeLists.value(Lists.BOXES, key, column)
	var margin: float = from.call("margin")
	var skinned: StyleBox = skin_box(look, from.call("frame"), Color.WHITE, margin)
	if skinned:
		return skinned
	var color := shaded(paint(look, from.call("color"), from.call("own")), from.call("shade"))
	var seen: float = from.call("seen")
	color.a *= (value(look, "opacity") if seen < 0.0 else seen) / 100.0
	var edge := paint(look, from.call("edge"), from.call("edge_own"))
	edge.a *= from.call("edge_seen") / 100.0
	var line := _line(look, Lists.BOXES, key)
	var style := box(look, color, edge, margin, line, not from.call("square"))
	if from.call("under"):
		style.set_border_width_all(0)
		style.border_width_bottom = maxi(1, _px(value(look, "edge_width") if line <= 0.0 else line))
	if from.call("left") >= 0.0:
		style.content_margin_left = _px(from.call("left"))
	if from.call("right") >= 0.0:
		style.content_margin_right = _px(from.call("right"))
	if from.call("shadow") and dot(look) <= 0:
		style.shadow_color = Color(0, 0, 0, 0.4)
		style.shadow_size = _px(value(look, "shadow"))
	return style


## The box of a style of button in one state: "normal", "hover", "pressed" or "disabled".
static func button_box(look: Dictionary, key: String, state: String) -> StyleBox:
	var from := func(column: String) -> Variant: return MadeLists.value(Lists.BUTTONS, key, column)
	if from.call("flat"):
		return StyleBoxEmpty.new() if state != "hover" else box(look, Color(paint(look, "text"), 0.12), Color.TRANSPARENT, 4.0, 0.0)
	var faded: bool = from.call("faded") < 100.0
	var tint: Color = {"hover": Color(1.18, 1.18, 1.18), "pressed": Color(0.78, 0.78, 0.78), "disabled": Color(0.7, 0.7, 0.7, 0.5) if faded else Color.WHITE}.get(state, Color.WHITE)
	# In a theme with pictures the accent button wears the picture of the title bar, so it stands out.
	var frame: String = from.call("frame")
	var side: float = from.call("side")
	var skinned := skin_box(look, frame if frame in look.get("skins", {}) or frame == "inset" else ("button" if frame else ""), tint, from.call("margin") if frame == "inset" else -1.0)
	if skinned:
		skinned.content_margin_left = maxf(skinned.content_margin_left, _px(side))
		skinned.content_margin_right = maxf(skinned.content_margin_right, _px(side))
		return skinned
	var color := paint(look, from.call("color"), from.call("own"))
	match state:
		"hover":
			color = color.lightened(from.call("hover") / 100.0)
		"pressed":
			color = color.darkened(from.call("press") / 100.0)
		"disabled":
			color.a *= from.call("faded") / 100.0
	var edge := paint(look, from.call("edge"), from.call("edge_own"))
	edge.a *= from.call("edge_faded" if state == "disabled" else "edge_seen") / 100.0
	if state == "hover":
		edge = paint(look, from.call("edge_hover"), edge)
	var style := box(look, color, edge, from.call("margin"), _line(look, Lists.BUTTONS, key))
	style.content_margin_left = _px(side)
	style.content_margin_right = _px(side)
	return style


# --- Theme --------------------------------------------------------------------


## The font of a theme. letters: another kind of the list than the theme has.
static func font(look: Dictionary, letters := "") -> Font:
	var kind: String = letters if letters else value(look, "letters")
	if not MadeLists.has(Lists.LETTERS, kind):
		kind = MadeLists.records(Lists.LETTERS).keys()[0]
	var file: String = MadeLists.value(Lists.LETTERS, kind, "file") if letters or not value(look, "font") else value(look, "font")
	var base: Font = load(file) as Font if file and ResourceLoader.exists(file) else null
	if base == null and MadeLists.value(Lists.LETTERS, kind, "own") and dot(look) <= 0:
		return null
	if base == null:
		var system := SystemFont.new()
		system.font_names = PackedStringArray(Array(str(MadeLists.value(Lists.LETTERS, kind, "families")).split(",", false)).map(func(name: String) -> String: return name.strip_edges()))
		system.font_weight = MadeLists.value(Lists.LETTERS, kind, "weight")
		system.font_italic = MadeLists.value(Lists.LETTERS, kind, "slanted")
		base = system
	if dot(look) > 0:
		# In a pixel theme the edges of the text are not smoothed.
		base = base.duplicate()
		for setting: Array in [["antialiasing", TextServer.FONT_ANTIALIASING_NONE], ["hinting", TextServer.HINTING_NONE], ["subpixel_positioning", TextServer.SUBPIXEL_POSITIONING_DISABLED]]:
			if setting[0] in base:
				base.set(setting[0], setting[1])
	return base


## Fills the theme from scratch, from the styles in theme_lists.gd.
static func fill(theme: Theme, look: Dictionary) -> void:
	theme.clear()
	theme.set_meta(META, look.duplicate(true))
	theme.set_meta(META + "_version", VERSION)
	var size := _px(value(look, "text_size"))
	var text: Color = value(look, "text")
	var edge: Color = value(look, "edge")
	var accent: Color = value(look, "accent")
	theme.default_font = font(look)
	theme.default_font_size = size
	# Texts
	theme.set_color("font_color", "Label", text)
	theme.set_color("default_color", "RichTextLabel", text)
	for key: String in MadeLists.records(Lists.TEXTS):
		_text_style(theme, look, key, size)
	# Boxes
	theme.set_stylebox("panel", "Panel", panel_box(look, "PanelContainer"))
	if theme.get_stylebox("panel", "Panel") is StyleBoxFlat:
		theme.get_stylebox("panel", "Panel").set_content_margin_all(0)
	else:
		theme.set_stylebox("panel", "Panel", skin_box(look, MadeLists.value(Lists.BOXES, "PanelContainer", "frame"), Color.WHITE, 0.0))
	theme.set_stylebox("panel", "PanelContainer", panel_box(look, "PanelContainer"))
	for key: String in MadeLists.records(Lists.BOXES):
		if key != "PanelContainer":
			theme.set_type_variation(Lists.type_of(key), "PanelContainer")
			theme.set_stylebox("panel", Lists.type_of(key), panel_box(look, key))
	# Buttons
	_button_style(theme, look, "Button", size)
	for key: String in MadeLists.records(Lists.BUTTONS):
		if key != "Button":
			_button_style(theme, look, key, size)
	for state: String in STATES:
		var key := _font_color_of(state)
		theme.set_color(key, "OptionButton", value(look, "button_text"))
		theme.set_color(key, "CheckBox", Color(text, 0.45 if state == "disabled" else 1.0))
	for type: String in ["Button", "CheckBox", "OptionButton"]:
		theme.set_stylebox("focus", type, StyleBoxEmpty.new())
		theme.set_color("font_hover_pressed_color", type, theme.get_color("font_color", "Button" if type != "CheckBox" else "CheckBox"))
		theme.set_color("font_focus_color", type, theme.get_color("font_color", "Button" if type != "CheckBox" else "CheckBox"))
		theme.set_constant("h_separation", type, _px(10))
	for state: String in STATES:
		theme.set_stylebox(state, "OptionButton", button_box(look, "Button", state))
		theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	theme.set_stylebox("hover_pressed", "CheckBox", StyleBoxEmpty.new())
	for icon: String in ["checked", "unchecked"]:
		theme.set_icon(icon, "CheckBox", _check_icon(roundi(size * 1.1), icon == "checked", well(look), edge, accent, dot(look) > 0))
	# Tabs
	var page := box(look, Color(well(look), value(look, "opacity") / 100.0), edge, 8.0, minf(value(look, "edge_width"), 2.0))
	page.corner_radius_top_left = 0
	theme.set_stylebox("panel", "TabContainer", page)
	for state: String in ["selected", "unselected", "hovered"]:
		var tab: StyleBox = skin_box(look, "tab", Color.WHITE if state == "selected" else Color(0.75, 0.75, 0.75), 6.0)
		if tab == null:
			var flat := box(look, value(look, "header") if state == "selected" else well(look).darkened(0.15 if state == "unselected" else 0.0), edge if state == "selected" else Color(edge, 0.45), 6.0, minf(value(look, "edge_width"), 2.0))
			flat.corner_radius_bottom_left = 0
			flat.corner_radius_bottom_right = 0
			tab = flat
		tab.content_margin_left = maxf(tab.content_margin_left, _px(value(look, "tab_side")))
		tab.content_margin_right = maxf(tab.content_margin_right, _px(value(look, "tab_side")))
		theme.set_stylebox("tab_" + state, "TabContainer", tab)
	theme.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	theme.set_color("font_selected_color", "TabContainer", value(look, "header_text"))
	theme.set_color("font_unselected_color", "TabContainer", value(look, "dim"))
	theme.set_color("font_hovered_color", "TabContainer", text)
	# Bars, slider, text field
	_bar_style(theme, look, "ProgressBar")
	for key: String in MadeLists.records(Lists.BARS):
		if key != "ProgressBar":
			_bar_style(theme, look, key)
	var rail := box(look, well(look).darkened(0.25), Color(edge, 0.6), 0.0, 1.0)
	rail.content_margin_top = _px(4)
	rail.content_margin_bottom = _px(4)
	theme.set_stylebox("slider", "HSlider", rail)
	for part: String in ["grabber_area", "grabber_area_highlight"]:
		var filled: StyleBoxFlat = rail.duplicate()
		filled.bg_color = accent
		theme.set_stylebox(part, "HSlider", filled)
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(icon, "HSlider", _knob_icon(roundi(size * 0.95), accent.lightened(0.25 if icon == "grabber_highlight" else 0.0), edge, dot(look) > 0))
	for state: String in ["normal", "focus", "read_only"]:
		var field := box(look, well(look).darkened(0.12), accent if state == "focus" else Color(edge, 0.7), 6.0, 1.0)
		field.draw_center = state != "focus"
		theme.set_stylebox(state, "LineEdit", field)
	theme.set_color("font_color", "LineEdit", text)
	theme.set_color("caret_color", "LineEdit", text)
	theme.set_color("font_placeholder_color", "LineEdit", Color(value(look, "dim"), 0.8))
	for type: String in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type, box(look, Color(0, 0, 0, 0.2), Color.TRANSPARENT, 4.0, 0.0))
		for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, type, box(look, Color(edge, 0.6 if state == "grabber" else 0.95), Color.TRANSPARENT, 4.0, 0.0))
	theme.set_stylebox("separator", "HSeparator", box(look, Color(edge, 0.5), Color.TRANSPARENT, 0.0, 0.0))
	theme.set_constant("separation", "HSeparator", _px(10))
	theme.set_stylebox("panel", "TooltipPanel", box(look, Color(well(look), 0.98), edge, 8.0, 1.0))
	theme.set_color("font_color", "TooltipLabel", text)
	for type: String in ["VBoxContainer", "HBoxContainer"]:
		theme.set_constant("separation", type, _px(value(look, "gap")))
	theme.set_constant("h_separation", "GridContainer", _px(value(look, "gap")))
	theme.set_constant("v_separation", "GridContainer", _px(value(look, "gap")))
	_extras(theme, look)


const STATES := ["normal", "hover", "pressed", "disabled"]


static func _font_color_of(state: String) -> String:
	return "font_color" if state == "normal" else "font_%s_color" % state


static func _text_style(theme: Theme, look: Dictionary, key: String, size: int) -> void:
	var type := Lists.type_of(key)
	theme.set_type_variation(type, "Label")
	theme.set_font_size("font_size", type, roundi(size * MadeLists.value(Lists.TEXTS, key, "size") / 100.0))
	theme.set_color("font_color", type, paint(look, MadeLists.value(Lists.TEXTS, key, "color"), MadeLists.value(Lists.TEXTS, key, "own")))
	if MadeLists.value(Lists.TEXTS, key, "letters"):
		var letters := font(look, MadeLists.value(Lists.TEXTS, key, "letters"))
		if letters:
			theme.set_font("font", type, letters)
	if MadeLists.value(Lists.TEXTS, key, "outline") > 0:
		theme.set_constant("outline_size", type, MadeLists.value(Lists.TEXTS, key, "outline"))
		theme.set_color("font_outline_color", type, MadeLists.value(Lists.TEXTS, key, "outline_color"))
	if MadeLists.value(Lists.TEXTS, key, "shade_color").a > 0.0:
		theme.set_color("font_shadow_color", type, MadeLists.value(Lists.TEXTS, key, "shade_color"))


static func _button_style(theme: Theme, look: Dictionary, key: String, size: int) -> void:
	var type := Lists.type_of(key)
	var from := func(column: String) -> Variant: return MadeLists.value(Lists.BUTTONS, key, column)
	var color := paint(look, from.call("text"), from.call("text_own"))
	# On a button that wears the picture of the title bar the text takes the color of the title.
	if from.call("text") == "on_accent" and look.get("skins", {}).has(from.call("frame")):
		color = value(look, "header_text")
	for state: String in STATES:
		theme.set_stylebox(state, type, button_box(look, key, state))
		theme.set_color(_font_color_of(state), type, Color(color, color.a * (from.call("text_faded") / 100.0 if state == "disabled" else 1.0)))
	if key == "Button":
		if from.call("size") != 100:
			theme.set_font_size("font_size", type, roundi(size * from.call("size") / 100.0))
	else:
		theme.set_type_variation(type, "Button")
		theme.set_stylebox("focus", type, StyleBoxEmpty.new())
		theme.set_color("font_hover_pressed_color", type, color)
		theme.set_color("font_focus_color", type, color)
		if from.call("size") != MadeLists.value(Lists.BUTTONS, "Button", "size"):
			theme.set_font_size("font_size", type, roundi(size * from.call("size") / 100.0))
	if from.call("letters"):
		var letters := font(look, from.call("letters"))
		if letters:
			theme.set_font("font", type, letters)


static func _bar_style(theme: Theme, look: Dictionary, key: String) -> void:
	var type := Lists.type_of(key)
	var from := func(column: String) -> Variant: return MadeLists.value(Lists.BARS, key, column)
	if key != "ProgressBar":
		theme.set_type_variation(type, "ProgressBar")
	var edge := paint(look, from.call("edge"), from.call("edge_own"))
	edge.a *= from.call("edge_seen") / 100.0
	theme.set_stylebox("background", type, box(look, well(look).darkened(from.call("deep") / 100.0), edge, 0.0, from.call("line")))
	theme.set_stylebox("fill", type, box(look, paint(look, from.call("color"), from.call("own")), Color.TRANSPARENT, 0.0, 0.0))
	if key == "ProgressBar" or from.call("text") != "text":
		theme.set_color("font_color", type, paint(look, from.call("text")))


## The list "Anything else"; last, so that it wins.
static func _extras(theme: Theme, look: Dictionary) -> void:
	for key: String in MadeLists.records(Lists.EXTRAS):
		var from := func(column: String) -> Variant: return MadeLists.value(Lists.EXTRAS, key, column)
		var type: String = from.call("type")
		var item: String = from.call("item")
		if not type.is_valid_ascii_identifier() or not item.is_valid_ascii_identifier():
			continue
		match from.call("kind"):
			"color":
				theme.set_color(item, type, paint(look, from.call("color"), from.call("own")))
			"number":
				theme.set_constant(item, type, from.call("number"))
			"size":
				theme.set_font_size(item, type, maxi(1, from.call("number")))
			"picture":
				var picture := MadeLists.picture(Lists.EXTRAS, key, "picture")
				if picture:
					theme.set_icon(item, type, picture)


static func _check_icon(side: int, checked: bool, back: Color, edge: Color, accent: Color, sharp: bool) -> Texture2D:
	var mark := "<path d='M4.5 10.5l4 4 7-8.5' fill='none' stroke='#%s' stroke-width='3' stroke-linecap='%s' stroke-linejoin='%s'/>" % [accent.to_html(false), "square" if sharp else "round", "miter" if sharp else "round"] if checked else ""
	return _svg("<rect x='1.5' y='1.5' width='17' height='17' rx='%d' fill='#%s' stroke='#%s' stroke-width='1.6'/>%s" % [0 if sharp else 2, back.darkened(0.15).to_html(false), edge.to_html(false), mark], side)


static func _knob_icon(side: int, color: Color, edge: Color, sharp: bool) -> Texture2D:
	if sharp:
		return _svg("<rect x='3' y='3' width='14' height='14' fill='#%s' stroke='#%s' stroke-width='2'/>" % [color.to_html(false), edge.darkened(0.3).to_html(false)], side)
	return _svg("<circle cx='10' cy='10' r='8' fill='#%s' stroke='#%s' stroke-width='2'/>" % [color.to_html(false), edge.darkened(0.3).to_html(false)], side)


static func _svg(body: String, side: int) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='20' height='20' viewBox='0 0 20 20'>%s</svg>" % body, maxf(side, 4.0) / 20.0)
	return ImageTexture.create_from_image(image)
