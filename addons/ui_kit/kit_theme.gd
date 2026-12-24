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

const COLORS := {
	"back": "Background", "edge": "Frame", "header": "Title bar", "header_text": "Title text",
	"text": "Text", "dim": "Muted text", "accent": "Accent", "button": "Button", "button_text": "Button text",
}
const NUMBERS := {"text_size": ["Text size", 10, 40], "round": ["Corner rounding", 0, 30], "edge_width": ["Frame width", 0, 8], "shadow": ["Shadow", 0, 30], "opacity": ["Background opacity", 20, 100]}

const READY := {
	"Medieval": {
		"back": Color("#1d2833"), "edge": Color("#b58c46"), "header": Color("#44542b"), "header_text": Color("#f3ead2"),
		"text": Color("#f4f1e8"), "dim": Color("#b9b3a3"), "accent": Color("#d8a93f"), "button": Color("#2f4358"), "button_text": Color("#f4ecd6"),
		"opacity": 97, "edge_width": 3, "round": 3, "shadow": 8, "text_size": 22, "font": "", "serif": true, "pixel": 0,
	},
	"Modern": {
		"back": Color("#22262b"), "edge": Color("#4a545e"), "header": Color("#2f363d"), "header_text": Color("#ffffff"),
		"text": Color("#eceff2"), "dim": Color("#9aa6b1"), "accent": Color("#e0912f"), "button": Color("#3a444e"), "button_text": Color("#ffffff"),
		"opacity": 94, "edge_width": 2, "round": 0, "shadow": 4, "text_size": 20, "font": "", "serif": false, "pixel": 0,
	},
	"Sci-fi": {
		"back": Color("#07141f"), "edge": Color("#2bb6d6"), "header": Color("#0d3a4c"), "header_text": Color("#c9f6ff"),
		"text": Color("#d7f3fa"), "dim": Color("#6fa3b3"), "accent": Color("#35e0ff"), "button": Color("#0f3242"), "button_text": Color("#c9f6ff"),
		"opacity": 88, "edge_width": 2, "round": 8, "shadow": 12, "text_size": 20, "font": "", "serif": false, "pixel": 0,
	},
	"Parchment": {
		"back": Color("#e6d3a8"), "edge": Color("#6b4a26"), "header": Color("#c9a66b"), "header_text": Color("#4a1f10"),
		"text": Color("#2e1d10"), "dim": Color("#705537"), "accent": Color("#9c2f1d"), "button": Color("#d2b57c"), "button_text": Color("#3a2413"),
		"opacity": 98, "edge_width": 4, "round": 2, "shadow": 8, "text_size": 22, "font": "", "serif": true, "pixel": 0,
	},
	"Plain": {
		"back": Color("#ffffff"), "edge": Color("#d4d8dd"), "header": Color("#f0f2f5"), "header_text": Color("#1b1f24"),
		"text": Color("#1b1f24"), "dim": Color("#68727c"), "accent": Color("#2f6fde"), "button": Color("#e8ebef"), "button_text": Color("#1b1f24"),
		"opacity": 97, "edge_width": 1, "round": 14, "shadow": 10, "text_size": 20, "font": "", "serif": false, "pixel": 0,
	},
	"Pixel": {
		"back": Color("#333c57"), "edge": Color("#1a1c2c"), "header": Color("#b13e53"), "header_text": Color("#f4f4f4"),
		"text": Color("#f4f4f4"), "dim": Color("#94b0c2"), "accent": Color("#ffcd75"), "button": Color("#3b5dc9"), "button_text": Color("#f4f4f4"),
		"opacity": 100, "edge_width": 3, "round": 0, "shadow": 0, "text_size": 22, "font": "", "serif": false, "pixel": 3,
		"skins": {
			"panel": {"file": FRAMES + "pixel_panel.png", "cut": [4, 4, 4, 4]},
			"inset": {"file": FRAMES + "pixel_inner.png", "cut": [3, 3, 3, 3]},
			"header": {"file": FRAMES + "pixel_title.png", "cut": [3, 3, 3, 3]},
			"button": {"file": FRAMES + "pixel_button.png", "cut": [3, 3, 3, 4]},
			"tab": {"file": FRAMES + "pixel_tab.png", "cut": [3, 3, 3, 3]},
		},
	},
}
## Places where a frame you drew can be used.
const SKINS := {"panel": "Panel", "inset": "Inner panel", "header": "Title bar", "button": "Button", "tab": "Tab"}


static func value(look: Dictionary, key: String) -> Variant:
	return look.get(key, READY["Medieval"].get(key))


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
	return READY["Medieval"].duplicate(true)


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
	return back.darkened(0.07 if back.get_luminance() > 0.4 else 0.28)


static func _panel(look: Dictionary, margin: float, shadow: bool) -> StyleBox:
	var skinned: StyleBox = skin_box(look, "panel", Color.WHITE, margin)
	if skinned:
		return skinned
	var style := box(look, Color(value(look, "back"), value(look, "opacity") / 100.0), value(look, "edge"), margin)
	if shadow and dot(look) <= 0:
		style.shadow_color = Color(0, 0, 0, 0.4)
		style.shadow_size = _px(value(look, "shadow"))
	return style


static func _button(look: Dictionary, color: Color, state: String) -> StyleBox:
	var tint: Color = {"hover": Color(1.18, 1.18, 1.18), "pressed": Color(0.78, 0.78, 0.78), "disabled": Color(0.7, 0.7, 0.7, 0.5)}.get(state, Color.WHITE)
	# In a theme with pictures the accent button wears the picture of the title bar, so it stands out.
	var accented: bool = color != value(look, "button")
	var skinned := skin_box(look, "header" if accented and look.get("skins", {}).has("header") else "button", tint)
	if skinned:
		skinned.content_margin_left = maxf(skinned.content_margin_left, _px(14))
		skinned.content_margin_right = maxf(skinned.content_margin_right, _px(14))
		return skinned
	match state:
		"hover":
			color = color.lightened(0.14)
		"pressed":
			color = color.darkened(0.2)
		"disabled":
			color = Color(color, 0.4)
	var edge: Color = value(look, "accent") if state == "hover" else Color(value(look, "edge"), 0.4 if state == "disabled" else 0.85)
	var style := box(look, color, edge, 5.0, minf(value(look, "edge_width"), 2.0))
	style.content_margin_left = _px(14)
	style.content_margin_right = _px(14)
	return style


# --- Theme --------------------------------------------------------------------


static func font(look: Dictionary) -> Font:
	var file: String = value(look, "font")
	var base: Font = load(file) if file and ResourceLoader.exists(file) else null
	if base == null and not value(look, "serif") and dot(look) <= 0:
		return null
	if base == null:
		var system := SystemFont.new()
		system.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Cambria", "Noto Serif", "DejaVu Serif", "serif"] if value(look, "serif") else ["Segoe UI", "Noto Sans", "DejaVu Sans", "sans-serif"])
		system.font_weight = 600 if value(look, "serif") else 400
		base = system
	if dot(look) > 0:
		# In a pixel theme the edges of the text are not smoothed.
		base = base.duplicate()
		for setting: Array in [["antialiasing", TextServer.FONT_ANTIALIASING_NONE], ["hinting", TextServer.HINTING_NONE], ["subpixel_positioning", TextServer.SUBPIXEL_POSITIONING_DISABLED]]:
			if setting[0] in base:
				base.set(setting[0], setting[1])
	return base


## Fills the theme from scratch. Extra types used: Title, Muted, Accent (text),
## Window, InnerPanel, TitleBar, TopBar (box), AccentButton, FlatButton, Slot (button).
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
	for variation: Array in [["Title", roundi(size * 1.4), value(look, "header_text")], ["Muted", roundi(size * 0.85), value(look, "dim")], ["Accent", size, accent]]:
		theme.set_type_variation(variation[0], "Label")
		theme.set_font_size("font_size", variation[0], variation[1])
		theme.set_color("font_color", variation[0], variation[2])
	# Boxes
	theme.set_stylebox("panel", "Panel", _panel(look, 0.0, false))
	theme.set_stylebox("panel", "PanelContainer", _panel(look, 12.0, false))
	theme.set_type_variation("WindowPanel", "PanelContainer")
	theme.set_stylebox("panel", "WindowPanel", _panel(look, 12.0, true))
	theme.set_type_variation("InnerPanel", "PanelContainer")
	var inset: StyleBox = skin_box(look, "inset", Color.WHITE, 8.0)
	theme.set_stylebox("panel", "InnerPanel", inset if inset else box(look, Color(well(look), value(look, "opacity") / 100.0), Color(edge, 0.45), 8.0, 1.0))
	theme.set_type_variation("TitleBar", "PanelContainer")
	var header: StyleBox = skin_box(look, "header", Color.WHITE, 6.0)
	if header == null:
		header = box(look, value(look, "header"), edge, 6.0, minf(value(look, "edge_width"), 2.0))
		header.content_margin_left = _px(12)
		header.content_margin_right = _px(6)
	theme.set_stylebox("panel", "TitleBar", header)
	theme.set_type_variation("TopBar", "PanelContainer")
	var bar := box(look, Color(value(look, "back"), value(look, "opacity") / 100.0), edge, 6.0, 0.0, false)
	bar.border_width_bottom = maxi(1, _px(value(look, "edge_width")))
	bar.content_margin_left = _px(14)
	bar.content_margin_right = _px(14)
	theme.set_stylebox("panel", "TopBar", bar)
	# Buttons
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var key := "font_color" if state == "normal" else "font_%s_color" % state
		theme.set_stylebox(state, "Button", _button(look, value(look, "button"), state))
		theme.set_color(key, "Button", Color(value(look, "button_text"), 0.45 if state == "disabled" else 1.0))
		theme.set_stylebox(state, "AccentButton", _button(look, accent, state))
		# On a button with a picture the background is the color of the picture; the text takes the button text color too.
		var on_accent: Color = value(look, "header_text") if look.get("skins", {}).has("header") else (Color("#1b1f24") if accent.get_luminance() > 0.5 else Color.WHITE)
		theme.set_color(key, "AccentButton", Color(on_accent, 0.45 if state == "disabled" else 1.0))
		var flat := StyleBoxEmpty.new() if state != "hover" else box(look, Color(text, 0.12), Color.TRANSPARENT, 4.0, 0.0)
		theme.set_stylebox(state, "FlatButton", flat)
		theme.set_color(key, "FlatButton", value(look, "header_text"))
		var slot: StyleBox = skin_box(look, "inset", {"hover": Color(1.2, 1.2, 1.2), "pressed": Color(0.8, 0.8, 0.8)}.get(state, Color.WHITE), 6.0)
		if slot == null:
			slot = box(look, well(look).lightened(0.06 if state == "hover" else 0.0), accent if state == "hover" else Color(edge, 0.55), 6.0, 1.0)
		theme.set_stylebox(state, "Slot", slot)
		theme.set_color(key, "Slot", text)
		theme.set_color(key, "OptionButton", value(look, "button_text"))
		theme.set_color(key, "CheckBox", Color(text, 0.45 if state == "disabled" else 1.0))
	for variation: String in ["AccentButton", "FlatButton", "Slot"]:
		theme.set_type_variation(variation, "Button")
		theme.set_stylebox("focus", variation, StyleBoxEmpty.new())
		theme.set_color("font_hover_pressed_color", variation, theme.get_color("font_color", variation))
		theme.set_color("font_focus_color", variation, theme.get_color("font_color", variation))
	theme.set_font_size("font_size", "FlatButton", roundi(size * 1.2))
	theme.set_font_size("font_size", "Slot", roundi(size * 0.8))
	for type: String in ["Button", "CheckBox", "OptionButton"]:
		theme.set_stylebox("focus", type, StyleBoxEmpty.new())
		theme.set_color("font_hover_pressed_color", type, theme.get_color("font_color", "Button" if type != "CheckBox" else "CheckBox"))
		theme.set_color("font_focus_color", type, theme.get_color("font_color", "Button" if type != "CheckBox" else "CheckBox"))
		theme.set_constant("h_separation", type, _px(10))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "OptionButton", _button(look, value(look, "button"), state))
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
		tab.content_margin_left = maxf(tab.content_margin_left, _px(16))
		tab.content_margin_right = maxf(tab.content_margin_right, _px(16))
		theme.set_stylebox("tab_" + state, "TabContainer", tab)
	theme.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	theme.set_color("font_selected_color", "TabContainer", value(look, "header_text"))
	theme.set_color("font_unselected_color", "TabContainer", value(look, "dim"))
	theme.set_color("font_hovered_color", "TabContainer", text)
	# Bar, slider, text field
	theme.set_stylebox("background", "ProgressBar", box(look, well(look).darkened(0.2), Color(edge, 0.7), 0.0, 1.0))
	theme.set_stylebox("fill", "ProgressBar", box(look, accent, Color.TRANSPARENT, 0.0, 0.0))
	theme.set_color("font_color", "ProgressBar", text)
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
	# Types of the ready-made parts: health and experience bar, tag.
	for variation: Array in [["HealthBar", Color("#c0392b")], ["ExperienceBar", accent]]:
		theme.set_type_variation(variation[0], "ProgressBar")
		theme.set_stylebox("fill", variation[0], box(look, variation[1], Color.TRANSPARENT, 0.0, 0.0))
		theme.set_stylebox("background", variation[0], box(look, well(look).darkened(0.3), Color(edge, 0.8), 0.0, 1.0))
	theme.set_type_variation("Tag", "PanelContainer")
	var tag := box(look, accent, Color.TRANSPARENT, 2.0, 0.0)
	tag.content_margin_left = _px(10)
	tag.content_margin_right = _px(10)
	theme.set_stylebox("panel", "Tag", tag)
	theme.set_type_variation("TagText", "Label")
	theme.set_font_size("font_size", "TagText", roundi(size * 0.75))
	theme.set_color("font_color", "TagText", Color("#1b1f24") if accent.get_luminance() > 0.5 else Color.WHITE)
	theme.set_stylebox("separator", "HSeparator", box(look, Color(edge, 0.5), Color.TRANSPARENT, 0.0, 0.0))
	theme.set_constant("separation", "HSeparator", _px(10))
	theme.set_stylebox("panel", "TooltipPanel", box(look, Color(well(look), 0.98), edge, 8.0, 1.0))
	theme.set_color("font_color", "TooltipLabel", text)
	for type: String in ["VBoxContainer", "HBoxContainer"]:
		theme.set_constant("separation", type, _px(8))
	theme.set_constant("h_separation", "GridContainer", _px(8))
	theme.set_constant("v_separation", "GridContainer", _px(8))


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
