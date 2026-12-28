@tool
## Everything the theme is made of, to be changed in the Definitions window of the UI Kit: ready-made themes, their colors
## and numbers, letters, and the looks of texts, boxes, buttons and bars. kit_theme.gd builds the Godot theme from it.
extends RefCounted

const FRAMES_IN := "res://addons/ui_kit/frames/"

## Colors a theme has. The first nine are used by the parts of Godot too.
const COLORS := {
	"file": "kit_colors", "title": "Theme colors",
	"about": "Colors every theme has a value for. Add your own (danger, good, magic...) and use them in the styles below. The ones the editor came with are used by lists, tabs and sliders as well; if you delete one, its first value is used there.",
	"first": {
		"back": {"name": "Background", "start": Color("#1d2833")},
		"edge": {"name": "Frame", "start": Color("#b58c46")},
		"header": {"name": "Title bar", "start": Color("#44542b")},
		"header_text": {"name": "Title text", "start": Color("#f3ead2")},
		"text": {"name": "Text", "start": Color("#f4f1e8")},
		"dim": {"name": "Muted text", "start": Color("#b9b3a3")},
		"accent": {"name": "Accent", "start": Color("#d8a93f")},
		"button": {"name": "Button", "start": Color("#2f4358")},
		"button_text": {"name": "Button text", "start": Color("#f4ecd6")},
	},
	"columns": [
		{"key": "start", "title": "In themes that do not say", "type": "color", "start": Color("#d8a93f")},
	],
}

const NUMBERS := {
	"file": "kit_theme_numbers", "title": "Theme numbers", "fixed": true,
	"about": "Sizes every theme has a value for: how they are called, how far they go and what a theme has that does not say. They are meant for a screen 1920 wide.",
	"first": {
		"text_size": {"name": "Text size", "start": 22, "low": 10, "high": 40},
		"round": {"name": "Corner rounding", "start": 3, "low": 0, "high": 30},
		"edge_width": {"name": "Frame width", "start": 3, "low": 0, "high": 8},
		"shadow": {"name": "Shadow", "start": 8, "low": 0, "high": 30},
		"opacity": {"name": "Background opacity", "start": 97, "low": 20, "high": 100},
		"pixel": {"name": "Pixel size (0 = off)", "start": 0, "low": 0, "high": 6},
		"gap": {"name": "Space between parts", "start": 8, "low": 0, "high": 40},
		"sink": {"name": "Sunken boxes darker by", "start": 28, "low": 0, "high": 80},
		"tab_side": {"name": "Width beside tab names", "start": 16, "low": 0, "high": 60},
	},
	"columns": [
		{"key": "start", "title": "In themes that do not say", "type": "number", "start": 0, "low": 0, "high": 200, "step": 1},
		{"key": "low", "title": "Lowest", "type": "number", "start": 0, "low": 0, "high": 200, "step": 1},
		{"key": "high", "title": "Highest", "type": "number", "start": 40, "low": 1, "high": 500, "step": 1},
		{"key": "hidden", "title": "Not in the Theme tab", "type": "flag", "start": false},
	],
}

const LETTERS := {
	"file": "kit_letters", "title": "Letters", "least": 1,
	"about": "Kinds of letters a theme or a style of text can have. A font file of the project wins over the fonts of the computer; for a game you give to others use a file, because not every computer has the same fonts.",
	"first": {
		"plain": {"name": "Plain", "own": true, "families": "Segoe UI, Noto Sans, DejaVu Sans, sans-serif", "weight": 400},
		"serif": {"name": "Serif text", "families": "Palatino Linotype, Book Antiqua, Cambria, Noto Serif, DejaVu Serif, serif", "weight": 600},
		"bold": {"name": "Bold", "families": "Segoe UI, Noto Sans, DejaVu Sans, sans-serif", "weight": 800},
		"narrow": {"name": "Narrow", "families": "Bahnschrift Condensed, Arial Narrow, Liberation Sans Narrow, sans-serif", "weight": 600},
		"typewriter": {"name": "Typewriter", "families": "Consolas, Courier New, DejaVu Sans Mono, monospace", "weight": 400},
		"handwriting": {"name": "Handwriting", "families": "Segoe Print, Ink Free, Comic Sans MS, cursive", "weight": 400},
	},
	"columns": [
		{"key": "file", "title": "Font file", "type": "file", "start": "", "filter": "*.ttf, *.otf, *.woff, *.woff2, *.fnt ; Font", "none": "none"},
		{"key": "families", "title": "... or fonts of the computer", "type": "text", "start": "sans-serif", "tip": "The first one that is there is used"},
		{"key": "weight", "title": "Thickness", "type": "number", "start": 400, "low": 100, "high": 900, "step": 50, "tip": "400: normal, 700: bold"},
		{"key": "slanted", "title": "Slanted", "type": "flag", "start": false},
		{"key": "own", "title": "Godot's own letters", "type": "flag", "start": false, "tip": "The built-in font of Godot instead; the fonts above are only used in a pixel theme"},
	],
}

## Places a drawn frame can be used in.
const FRAMES := {
	"file": "kit_frames", "title": "Picture frames",
	"about": "Places of a theme that can wear a drawn frame instead of colors. The styles say which one they wear. Draw one in the Draw tab.",
	"first": {
		"panel": {"name": "Panel"},
		"inset": {"name": "Inner panel"},
		"header": {"name": "Title bar"},
		"button": {"name": "Button"},
		"tab": {"name": "Tab"},
	},
	"columns": [],
}

const LINES := {"theme": "As the theme", "thin": "As the theme, 2 at most", "exact": "Exactly this"}

## Styles of text. The key is the name of the theme type in Godot.
const TEXTS := {
	"file": "kit_texts", "title": "Texts",
	"about": "Styles a text can have. Select a text in the scene and choose one at the top of the UI Kit.",
	"first": {
		"Title": {"name": "Title", "size": 140, "color": "header_text"},
		"Muted": {"name": "Muted", "size": 85, "color": "dim"},
		"Accent": {"name": "Accent", "color": "accent"},
		"TagText": {"name": "On a tag", "size": 75, "color": "on_accent"},
	},
	"columns": [
		{"key": "size", "title": "Size", "type": "number", "start": 100, "low": 20, "high": 600, "step": 5, "unit": "% of the text"},
		{"key": "color", "title": "Color", "type": "one", "start": "text", "paints": true, "again": true},
		{"key": "own", "title": "Its own color", "type": "color", "start": Color.WHITE, "only": ["color", [""]]},
		{"key": "letters", "title": "Letters", "type": "one", "start": "", "records": "kit_letters", "none": "As the theme"},
		{"key": "outline", "title": "Outline", "type": "number", "start": 0, "low": 0, "high": 30, "step": 1, "unit": "px"},
		{"key": "outline_color", "title": "Outline color", "type": "color", "start": Color(0, 0, 0, 0.8)},
		{"key": "shade_color", "title": "Shadow below", "type": "color", "start": Color(0, 0, 0, 0)},
	],
}

const BOXES := {
	"file": "kit_boxes", "title": "Boxes",
	"about": "Styles a panel can have. \"Panel\" is the one every panel has that says nothing.",
	"first": {
		"PanelContainer": {"name": "Panel", "frame": "panel"},
		"WindowPanel": {"name": "Window", "shadow": true, "frame": "panel"},
		"InnerPanel": {"name": "Inner panel", "color": "well", "edge_seen": 45, "line_how": "exact", "line": 1, "margin": 8, "frame": "inset"},
		"TitleBar": {"name": "Title bar", "color": "header", "seen": 100, "line_how": "thin", "margin": 6, "left": 12, "right": 6, "frame": "header"},
		"TopBar": {"name": "Top bar", "line_how": "exact", "line": 0, "under": true, "square": true, "margin": 6, "left": 14, "right": 14},
		"Tag": {"name": "Tag", "color": "accent", "seen": 100, "edge_seen": 0, "line_how": "exact", "line": 0, "margin": 2, "left": 10, "right": 10},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "one", "start": "back", "paints": true, "again": true},
		{"key": "own", "title": "Its own color", "type": "color", "start": Color("#1d2833"), "only": ["color", [""]]},
		{"key": "shade", "title": "Lighter / darker", "type": "number", "start": 0, "low": -100, "high": 100, "step": 1, "unit": "%"},
		{"key": "seen", "title": "Opacity", "type": "number", "start": -1, "low": -1, "high": 100, "step": 1, "unit": "%", "tip": "-1: as the background of the theme"},
		{"key": "edge", "title": "Frame", "type": "one", "start": "edge", "paints": true, "again": true},
		{"key": "edge_own", "title": "Its own frame color", "type": "color", "start": Color("#b58c46"), "only": ["edge", [""]]},
		{"key": "edge_seen", "title": "Frame opacity", "type": "number", "start": 100, "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "line_how", "title": "Frame width", "type": "choice", "start": "theme", "options": LINES, "again": true},
		{"key": "line", "title": "... this wide", "type": "number", "start": 1, "low": 0, "high": 20, "step": 1, "only": ["line_how", ["exact"]]},
		{"key": "under", "title": "Line only below", "type": "flag", "start": false},
		{"key": "square", "title": "Corners never round", "type": "flag", "start": false},
		{"key": "shadow", "title": "Shadow", "type": "flag", "start": false},
		{"key": "margin", "title": "Space inside", "type": "number", "start": 12, "low": 0, "high": 200, "step": 1},
		{"key": "left", "title": "... on the left", "type": "number", "start": -1, "low": -1, "high": 200, "step": 1, "tip": "-1: the same"},
		{"key": "right", "title": "... on the right", "type": "number", "start": -1, "low": -1, "high": 200, "step": 1, "tip": "-1: the same"},
		{"key": "frame", "title": "Wears the frame", "type": "one", "start": "", "records": "kit_frames", "none": "None, only colors", "tip": "If the theme has a picture for it"},
	],
}

const BUTTONS := {
	"file": "kit_buttons", "title": "Buttons",
	"about": "Styles a button can have. \"Button\" is the one every button has that says nothing.",
	"first": {
		"Button": {"name": "Button", "color": "button", "text": "button_text", "frame": "button"},
		"AccentButton": {"name": "Accent", "color": "accent", "text": "on_accent", "frame": "header"},
		"FlatButton": {"name": "Without a box", "flat": true, "text": "header_text", "size": 120, "text_faded": 100},
		"Slot": {"name": "Item box", "color": "well", "hover": 6, "press": 0, "faded": 100, "edge_seen": 55, "edge_faded": 55, "line_how": "exact", "line": 1, "margin": 6, "side": 6, "text": "text", "text_faded": 100, "size": 80, "frame": "inset"},
	},
	"columns": [
		{"key": "flat", "title": "Only seen when touched", "type": "flag", "start": false, "again": true},
		{"key": "color", "title": "Color", "type": "one", "start": "button", "paints": true, "again": true, "only": ["flat", [false]]},
		{"key": "own", "title": "Its own color", "type": "color", "start": Color("#a8322a"), "only": ["color", [""]]},
		{"key": "hover", "title": "Lighter when touched", "type": "number", "start": 14, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["flat", [false]]},
		{"key": "press", "title": "Darker when pressed", "type": "number", "start": 20, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["flat", [false]]},
		{"key": "faded", "title": "Opacity when it cannot be used", "type": "number", "start": 40, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["flat", [false]]},
		{"key": "text", "title": "Text color", "type": "one", "start": "button_text", "paints": true, "again": true},
		{"key": "text_own", "title": "Its own text color", "type": "color", "start": Color.WHITE, "only": ["text", [""]]},
		{"key": "text_faded", "title": "Text when it cannot be used", "type": "number", "start": 45, "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "size", "title": "Text size", "type": "number", "start": 100, "low": 20, "high": 400, "step": 5, "unit": "%"},
		{"key": "letters", "title": "Letters", "type": "one", "start": "", "records": "kit_letters", "none": "As the theme"},
		{"key": "edge", "title": "Frame", "type": "one", "start": "edge", "paints": true, "again": true, "only": ["flat", [false]]},
		{"key": "edge_own", "title": "Its own frame color", "type": "color", "start": Color("#b58c46"), "only": ["edge", [""]]},
		{"key": "edge_seen", "title": "Frame opacity", "type": "number", "start": 85, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["flat", [false]]},
		{"key": "edge_faded", "title": "... when it cannot be used", "type": "number", "start": 40, "low": 0, "high": 100, "step": 1, "unit": "%", "only": ["flat", [false]]},
		{"key": "edge_hover", "title": "Frame when touched", "type": "one", "start": "accent", "paints": true, "only": ["flat", [false]]},
		{"key": "line_how", "title": "Frame width", "type": "choice", "start": "thin", "options": LINES, "again": true, "only": ["flat", [false]]},
		{"key": "line", "title": "... this wide", "type": "number", "start": 1, "low": 0, "high": 20, "step": 1, "only": ["line_how", ["exact"]]},
		{"key": "margin", "title": "Space above and below", "type": "number", "start": 5, "low": 0, "high": 100, "step": 1, "only": ["flat", [false]]},
		{"key": "side", "title": "Space beside the text", "type": "number", "start": 14, "low": 0, "high": 200, "step": 1, "only": ["flat", [false]]},
		{"key": "frame", "title": "Wears the frame", "type": "one", "start": "", "records": "kit_frames", "none": "None, only colors", "tip": "If the theme has a picture for it", "only": ["flat", [false]]},
	],
}

const BARS := {
	"file": "kit_bars", "title": "Bars",
	"about": "Styles a bar can have: health, mana, hunger... \"Bar\" is the one every bar has that says nothing.",
	"first": {
		"ProgressBar": {"name": "Bar", "color": "accent", "deep": 20, "edge_seen": 70},
		"HealthBar": {"name": "Health", "color": "", "own": Color("#c0392b")},
		"ExperienceBar": {"name": "Experience", "color": "accent"},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "one", "start": "", "paints": true, "again": true},
		{"key": "own", "title": "Its own color", "type": "color", "start": Color("#3b6fd1"), "only": ["color", [""]]},
		{"key": "deep", "title": "Empty part darker by", "type": "number", "start": 30, "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "edge", "title": "Frame", "type": "one", "start": "edge", "paints": true, "again": true},
		{"key": "edge_own", "title": "Its own frame color", "type": "color", "start": Color("#b58c46"), "only": ["edge", [""]]},
		{"key": "edge_seen", "title": "Frame opacity", "type": "number", "start": 80, "low": 0, "high": 100, "step": 1, "unit": "%"},
		{"key": "line", "title": "Frame width", "type": "number", "start": 1, "low": 0, "high": 20, "step": 1},
		{"key": "text", "title": "Text color", "type": "one", "start": "text", "paints": true},
	],
}

## Anything else a Godot theme can hold.
const EXTRAS := {
	"file": "kit_theme_extras", "title": "Anything else",
	"about": "Single values of the Godot theme the lists above do not reach; they are set last. Which ones there are stands in the help of Godot, at the end of every node under \"Theme Properties\".",
	"first": {},
	"columns": [
		{"key": "type", "title": "Node or style", "type": "text", "start": "TabContainer"},
		{"key": "item", "title": "Property", "type": "text", "start": "font_selected_color"},
		{"key": "kind", "title": "It is a", "type": "choice", "start": "color", "options": {"color": "Color", "number": "Number", "size": "Text size", "picture": "Icon"}, "again": true},
		{"key": "color", "title": "Color", "type": "one", "start": "accent", "paints": true, "again": true, "only": ["kind", ["color"]]},
		{"key": "own", "title": "Its own color", "type": "color", "start": Color.WHITE, "only": ["color", [""]]},
		{"key": "number", "title": "Number", "type": "number", "start": 8, "low": -500, "high": 1000, "step": 1, "only": ["kind", ["number", "size"]]},
		{"key": "picture", "title": "Icon", "type": "icon", "start": null, "only": ["kind", ["picture"]]},
	],
}

## Ready-made themes. Their colors and numbers are the ones above.
const THEMES := {
	"file": "kit_themes", "title": "Themes", "least": 1,
	"about": "The buttons at the top of the Theme tab. The easiest way to a new one: change the theme in the tab until you like it, then \"Keep as a theme\". Drawn frames are kept with it.",
	"first": {
		"medieval": {
			"name": "Medieval",
			"back": Color("#1d2833"), "edge": Color("#b58c46"), "header": Color("#44542b"), "header_text": Color("#f3ead2"),
			"text": Color("#f4f1e8"), "dim": Color("#b9b3a3"), "accent": Color("#d8a93f"), "button": Color("#2f4358"), "button_text": Color("#f4ecd6"),
			"opacity": 97, "edge_width": 3, "round": 3, "shadow": 8, "text_size": 22, "font": "", "letters": "serif", "pixel": 0,
		},
		"modern": {
			"name": "Modern",
			"back": Color("#22262b"), "edge": Color("#4a545e"), "header": Color("#2f363d"), "header_text": Color("#ffffff"),
			"text": Color("#eceff2"), "dim": Color("#9aa6b1"), "accent": Color("#e0912f"), "button": Color("#3a444e"), "button_text": Color("#ffffff"),
			"opacity": 94, "edge_width": 2, "round": 0, "shadow": 4, "text_size": 20, "font": "", "letters": "plain", "pixel": 0,
		},
		"sci_fi": {
			"name": "Sci-fi",
			"back": Color("#07141f"), "edge": Color("#2bb6d6"), "header": Color("#0d3a4c"), "header_text": Color("#c9f6ff"),
			"text": Color("#d7f3fa"), "dim": Color("#6fa3b3"), "accent": Color("#35e0ff"), "button": Color("#0f3242"), "button_text": Color("#c9f6ff"),
			"opacity": 88, "edge_width": 2, "round": 8, "shadow": 12, "text_size": 20, "font": "", "letters": "plain", "pixel": 0,
		},
		"parchment": {
			"name": "Parchment",
			"back": Color("#e6d3a8"), "edge": Color("#6b4a26"), "header": Color("#c9a66b"), "header_text": Color("#4a1f10"),
			"text": Color("#2e1d10"), "dim": Color("#705537"), "accent": Color("#9c2f1d"), "button": Color("#d2b57c"), "button_text": Color("#3a2413"),
			"opacity": 98, "edge_width": 4, "round": 2, "shadow": 8, "text_size": 22, "font": "", "letters": "serif", "pixel": 0,
		},
		"plain": {
			"name": "Plain",
			"back": Color("#ffffff"), "edge": Color("#d4d8dd"), "header": Color("#f0f2f5"), "header_text": Color("#1b1f24"),
			"text": Color("#1b1f24"), "dim": Color("#68727c"), "accent": Color("#2f6fde"), "button": Color("#e8ebef"), "button_text": Color("#1b1f24"),
			"opacity": 97, "edge_width": 1, "round": 14, "shadow": 10, "text_size": 20, "font": "", "letters": "plain", "pixel": 0,
		},
		"pixel": {
			"name": "Pixel",
			"back": Color("#333c57"), "edge": Color("#1a1c2c"), "header": Color("#b13e53"), "header_text": Color("#f4f4f4"),
			"text": Color("#f4f4f4"), "dim": Color("#94b0c2"), "accent": Color("#ffcd75"), "button": Color("#3b5dc9"), "button_text": Color("#f4f4f4"),
			"opacity": 100, "edge_width": 3, "round": 0, "shadow": 0, "text_size": 22, "font": "", "letters": "plain", "pixel": 3,
			"skins": {
				"panel": {"file": FRAMES_IN + "pixel_panel.png", "cut": [4, 4, 4, 4]},
				"inset": {"file": FRAMES_IN + "pixel_inner.png", "cut": [3, 3, 3, 3]},
				"header": {"file": FRAMES_IN + "pixel_title.png", "cut": [3, 3, 3, 3]},
				"button": {"file": FRAMES_IN + "pixel_button.png", "cut": [3, 3, 3, 4]},
				"tab": {"file": FRAMES_IN + "pixel_tab.png", "cut": [3, 3, 3, 3]},
			},
		},
	},
	"columns": [
		{"key": "letters", "title": "Letters", "type": "one", "start": "serif", "records": "kit_letters"},
		{"key": "font", "title": "Font file", "type": "file", "start": "", "filter": "*.ttf, *.otf, *.woff, *.woff2, *.fnt ; Font", "none": "none", "tip": "Wins over the letters"},
	],
}
const ALL := [COLORS, NUMBERS, LETTERS, FRAMES, TEXTS, BOXES, BUTTONS, BARS, EXTRAS]
## Names a color column can hold besides the colors of the theme.
const DERIVED := {"well": "Background, sunken", "on_accent": "Dark or light, to be read on the accent"}


## The list of themes with a column for every color and number a theme has.
static func themes() -> Dictionary:
	var list := THEMES.duplicate()
	var columns := []
	for key: String in MadeLists.records(COLORS):
		columns.append({"key": key, "title": MadeLists.title(COLORS, key), "type": "color", "start": MadeLists.value(COLORS, key, "start")})
	for key: String in MadeLists.records(NUMBERS):
		columns.append({"key": key, "title": MadeLists.title(NUMBERS, key), "type": "number", "start": MadeLists.value(NUMBERS, key, "start"), "low": MadeLists.value(NUMBERS, key, "low"), "high": MadeLists.value(NUMBERS, key, "high"), "step": 1})
	list["columns"] = columns + THEMES["columns"]
	return list


## What a color column can be: colors of the theme, colors made from them, "" for its own.
static func paints() -> Dictionary:
	var result := {}
	for key: String in MadeLists.records(COLORS):
		result[key] = MadeLists.title(COLORS, key)
	result.merge(DERIVED)
	return result


## Name of the theme type of a style: "danger_text" -> "DangerText"; the first ones are called as they are.
static func type_of(key: String) -> String:
	return key if key != key.to_lower() else key.to_pascal_case()


## Changes when anything the theme is built from changes.
static func state() -> int:
	return hash(ALL.map(func(list: Dictionary) -> Dictionary: return MadeLists.records(list)))
