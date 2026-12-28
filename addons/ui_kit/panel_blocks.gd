@tool
## What the Panel Maker builds: a panel is a dictionary, its "design":
##     {"kind": "window", "name": "Shop", "title": "Shop", "width": 360, ..., "blocks": [{"make": "text", "text": "Hello"}, ...]}
## build() turns it into ordinary Godot nodes. The design is kept on the top node, so the panel can be opened in the maker again.
extends RefCounted

const P = preload("kit_parts.gd")
const T = preload("kit_templates.gd")
const Lists = preload("kit_lists.gd")
const ThemeLists = preload("theme_lists.gd")
const Icons_ := "res://addons/ui_kit/icons/"
const META := "kit_design"

const PLACES := {
	"middle": "Middle", "top": "Top, middle", "bottom": "Bottom, middle", "left": "Left, middle", "right": "Right, middle",
	"top_left": "Top left", "top_right": "Top right", "bottom_left": "Bottom left", "bottom_right": "Bottom right",
	"top_wide": "Along the top", "bottom_wide": "Along the bottom", "left_wide": "Along the left", "right_wide": "Along the right", "full": "Whole screen", "free": "No place (a part)",
}
const PRESETS := {
	"middle": Control.PRESET_CENTER, "top": Control.PRESET_CENTER_TOP, "bottom": Control.PRESET_CENTER_BOTTOM, "left": Control.PRESET_CENTER_LEFT, "right": Control.PRESET_CENTER_RIGHT,
	"top_left": Control.PRESET_TOP_LEFT, "top_right": Control.PRESET_TOP_RIGHT, "bottom_left": Control.PRESET_BOTTOM_LEFT, "bottom_right": Control.PRESET_BOTTOM_RIGHT,
	"top_wide": Control.PRESET_TOP_WIDE, "bottom_wide": Control.PRESET_BOTTOM_WIDE, "left_wide": Control.PRESET_LEFT_WIDE, "right_wide": Control.PRESET_RIGHT_WIDE, "full": Control.PRESET_FULL_RECT,
}
const EFFECTS := {"none": "None", "grow": "Grows", "above": "From above", "below": "From below", "left": "From the left", "right": "From the right", "fade": "Fades in"}
const FLOWS := {"column": "Below each other", "row": "Side by side", "wrap": "Side by side, more lines", "grid": "Grid"}
const CLEAR := Color(0, 0, 0, 0)

## Kinds of panels the Panel Maker starts with; every setting can still be changed for a single panel.
const KINDS := {
	"file": "kit_panel_kinds", "title": "Kinds of panels", "least": 1,
	"about": "What a new panel of the Panel Maker starts as. \"Keep as a kind of panel\" in the maker adds one.",
	"first": {
		"window": {"name": "Window", "about": "Has a title, can be closed and dragged"},
		"card": {"name": "Card", "about": "Box in the middle of the screen", "bar": false, "width": 320, "drag": false},
		"question": {"name": "Question", "about": "Card that darkens the game behind it", "bar": false, "width": 340, "drag": false, "dark": Color(0, 0, 0, 0.6), "effect": "fade"},
		"side": {"name": "Side panel", "about": "Along the right edge, slides in", "place": "right_wide", "width": 300, "drag": false, "effect": "right"},
		"corner": {"name": "Corner of the screen", "about": "Always seen while playing: health, map, quests", "box": "PanelContainer", "bar": false, "place": "top_left", "width": 0, "edge": 12, "opens": false},
		"top_bar": {"name": "Bar at the top", "about": "Money, date, menu buttons side by side", "box": "TopBar", "bar": false, "place": "top_wide", "width": 0, "edge": 0, "flow": "row", "opens": false},
		"bottom_bar": {"name": "Bar at the bottom", "about": "Spells, building buttons, tools", "box": "PanelContainer", "bar": false, "place": "bottom", "width": 0, "edge": 8, "flow": "row", "opens": false},
		"message": {"name": "Message", "about": "Small box at the bottom right", "bar": false, "place": "bottom_right", "width": 300, "edge": 16, "drag": false, "effect": "below"},
		"screen": {"name": "Whole screen", "about": "Main menu, loading, end of the game", "bar": false, "place": "full", "width": 460, "dark": Color(0.05, 0.06, 0.08, 0.92), "box": "", "drag": false, "effect": "fade", "edge": 0},
		"part": {"name": "Part", "about": "No panel, only its contents; for the Part tab", "box": "", "bar": false, "place": "free", "width": 0, "opens": false, "flow": "row"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "bar", "title": "Title bar", "type": "flag", "start": true, "again": true},
		{"key": "close", "title": "Close button", "type": "flag", "start": true, "only": ["bar", [true]]},
		{"key": "icon", "title": "Icon in the title", "type": "icon", "start": null, "only": ["bar", [true]]},
		{"key": "box", "title": "Its box", "type": "one", "start": "WindowPanel", "records": "kit_boxes", "none": "None"},
		{"key": "dark", "title": "Darkens the screen", "type": "color", "start": CLEAR, "tip": "Transparent: no. The panel then stands in the middle of it"},
		{"key": "place", "title": "Place", "type": "choice", "start": "middle", "options": PLACES},
		{"key": "edge", "title": "Away from the edge", "type": "number", "start": 12, "low": 0, "high": 400, "step": 1},
		{"key": "width", "title": "Width", "type": "number", "start": 360, "low": 0, "high": 4000, "step": 10, "tip": "At least this wide; it grows with what is inside"},
		{"key": "height", "title": "Height", "type": "number", "start": 0, "low": 0, "high": 4000, "step": 10, "tip": "At least this high; 0: as high as what is inside"},
		{"key": "scroll", "title": "Scrolls after", "type": "number", "start": 0, "low": 0, "high": 4000, "step": 10, "tip": "The contents get this height and scroll; 0: no scrolling"},
		{"key": "flow", "title": "Contents stand", "type": "choice", "start": "column", "options": FLOWS, "again": true},
		{"key": "columns", "title": "Columns", "type": "number", "start": 3, "low": 1, "high": 30, "step": 1, "only": ["flow", ["grid"]]},
		{"key": "gap", "title": "Space between", "type": "number", "start": -1, "low": -1, "high": 200, "step": 1, "tip": "-1: as the theme"},
		{"key": "opens", "title": "Opens and closes", "type": "flag", "start": true, "again": true, "tip": "Works as a window: $Name.open(), $Name.close(); buttons can open it without code"},
		{"key": "drag", "title": "Can be dragged", "type": "flag", "start": true, "only": ["opens", [true]]},
		{"key": "effect", "title": "Appears", "type": "choice", "start": "grow", "options": EFFECTS, "only": ["opens", [true]]},
		{"key": "time", "title": "... in", "type": "number", "start": 0.18, "low": 0, "high": 2, "step": 0.02, "unit": "s", "only": ["opens", [true]]},
		{"key": "hotkey", "title": "Key", "type": "text", "start": "", "tip": "I, B, Tab, Escape, F1... opens and closes it", "only": ["opens", [true]]},
		{"key": "closed", "title": "Closed at first", "type": "flag", "start": false, "only": ["opens", [true]]},
	],
}

## Fields every block has besides its own.
const COMMON := [
	{"key": "node", "title": "Name in code", "type": "text", "start": "", "tip": "$Name; empty: made from its text"},
	{"key": "fills", "title": "In its line", "type": "choice", "start": "", "options": {"": "As usual", "fill": "Fills the width", "start": "Left", "center": "Middle", "end": "Right", "both": "Fills width and height"}},
	{"key": "wide", "title": "At least this wide", "type": "number", "start": 0, "low": 0, "high": 4000, "step": 5},
	{"key": "high", "title": "At least this high", "type": "number", "start": 0, "low": 0, "high": 4000, "step": 5},
	{"key": "tip", "title": "Tooltip", "type": "text", "start": ""},
]
const VALUE := {"key": "value_name", "title": "Value of the game", "type": "one", "start": "", "values": true, "tip": "Shows this value of game/values.gd and follows it"}
const DOES := {"": "Nothing yet", "close": "Closes this panel", "0": "Opens a scene", "1": "Starts the scene again", "2": "Ends the game", "3": "Adds to a value", "4": "Sets a value", "5": "Saves the game", "6": "Loads the game"}

## What a block can be made as: title, whether it holds others, and its own fields.
const MAKERS := {
	"text": {"title": "Text", "fields": [
		{"key": "text", "title": "Text", "type": "long", "start": "Text", "tip": "{gold} shows a value of the game and follows it"},
		{"key": "style", "title": "Style", "type": "one", "start": "", "records": "kit_texts", "none": "Normal"},
		{"key": "align", "title": "Stands", "type": "choice", "start": "left", "options": {"left": "Left", "center": "Middle", "right": "Right"}},
		{"key": "wrap", "title": "More lines if needed", "type": "flag", "start": false},
	]},
	"heading": {"title": "Heading with a line", "fields": [{"key": "text", "title": "Text", "type": "text", "start": "Heading"}, {"key": "style", "title": "Style", "type": "one", "start": "Accent", "records": "kit_texts", "none": "Normal"}]},
	"row": {"title": "Row with a box", "fields": [
		{"key": "icon", "title": "Icon", "type": "icon", "start": null},
		{"key": "flag", "title": "Flag instead", "type": "color", "start": CLEAR, "tip": "A small piece of cloth in this color; transparent: none"},
		{"key": "text", "title": "Name", "type": "text", "start": "Name"},
		{"key": "sub", "title": "Small text below", "type": "text", "start": ""},
		{"key": "value", "title": "Value", "type": "text", "start": ""},
		{"key": "bar", "title": "Bar", "type": "number", "start": -1, "low": -1, "high": 100, "step": 1, "unit": "%", "tip": "-1: none"},
		{"key": "bar_style", "title": "Style of the bar", "type": "one", "start": "ExperienceBar", "records": "kit_bars", "none": "Normal"},
		{"key": "tag", "title": "Tag", "type": "text", "start": ""},
		{"key": "buttons", "title": "Buttons", "type": "text", "start": "", "tip": "With commas between them: Buy, Sell"},
		{"key": "box", "title": "Its box", "type": "one", "start": "InnerPanel", "records": "kit_boxes", "none": "None"},
	]},
	"pair": {"title": "Name and value", "fields": [
		{"key": "text", "title": "Name", "type": "text", "start": "Population"},
		{"key": "value", "title": "Value", "type": "text", "start": "12,000", "tip": "{population} shows a value of the game and follows it"},
	]},
	"counter": {"title": "Number of the game", "fields": [
		VALUE,
		{"key": "icon", "title": "Icon", "type": "icon", "start": Icons_ + "money.svg"},
		{"key": "text", "title": "Name", "type": "text", "start": "Gold"},
		{"key": "amount", "title": "Shown in the editor", "type": "number", "start": 250, "low": -1000000, "high": 1000000000, "step": 1},
		{"key": "rise", "title": "Increase next to it", "type": "number", "start": 0, "low": -1000000, "high": 1000000, "step": 1},
	]},
	"bar": {"title": "Bar", "fields": [
		VALUE,
		{"key": "icon", "title": "Icon", "type": "icon", "start": Icons_ + "heart.svg"},
		{"key": "style", "title": "Style", "type": "one", "start": "HealthBar", "records": "kit_bars", "none": "Normal"},
		{"key": "level", "title": "With a level", "type": "flag", "start": false, "tip": "\"Level 3\" instead of the icon; a full bar raises it"},
		{"key": "amount", "title": "Shown in the editor", "type": "number", "start": 80, "low": 0, "high": 1000000, "step": 1},
		{"key": "most", "title": "Full at", "type": "number", "start": 100, "low": 1, "high": 1000000, "step": 1},
		{"key": "text", "title": "Text in it", "type": "text", "start": "{value} / {max}", "tip": "{value}, {max}, {percent}; empty: none"},
		{"key": "thick", "title": "Thickness", "type": "number", "start": 22, "low": 2, "high": 200, "step": 1},
	]},
	"button": {"title": "Button", "fields": [
		{"key": "text", "title": "Text", "type": "text", "start": "Button"},
		{"key": "icon", "title": "Icon", "type": "icon", "start": null},
		{"key": "style", "title": "Style", "type": "one", "start": "Button", "records": "kit_buttons"},
		{"key": "does", "title": "When pressed", "type": "choice", "start": "", "options": DOES, "again": true, "tip": "For anything else: Write code, after it is in a scene"},
		{"key": "scene", "title": "Which scene", "type": "file", "start": "", "filter": "*.tscn ; Scene", "only": ["does", ["0"]]},
		{"key": "value_name", "title": "Which value", "type": "one", "start": "", "values": true, "only": ["does", ["3", "4"]]},
		{"key": "amount", "title": "This much", "type": "number", "start": 10, "low": -1000000, "high": 1000000, "step": 1, "only": ["does", ["3", "4"]]},
		{"key": "slot", "title": "Save slot", "type": "number", "start": 1, "low": 1, "high": 99, "step": 1, "only": ["does", ["5", "6"]]},
	]},
	"buttons": {"title": "Row of buttons", "fields": [
		{"key": "lines", "title": "One in a line", "type": "long", "start": "* Yes\nNo", "tip": "* at the start: the button that stands out"},
		{"key": "below", "title": "Below each other", "type": "flag", "start": false},
		{"key": "closes", "title": "They close the panel", "type": "flag", "start": true},
		{"key": "thick", "title": "Height", "type": "number", "start": 36, "low": 10, "high": 300, "step": 1},
	]},
	"boxes": {"title": "Boxes", "fields": [
		{"key": "lines", "title": "One in a line", "type": "long", "start": "sword | Sword | 1\nheart | Potion | 3\nkey | Key | 1", "lines": true, "tip": "icon | name | number\nThe icon is one of the Icon tab (sword) or a file of the project"},
		{"key": "as", "title": "They are", "type": "choice", "start": "items", "options": {"items": "Items with a count", "buy": "Things to buy, the number is the price", "plain": "Only icons"}, "again": true},
		VALUE_PAYS,
		{"key": "columns", "title": "Side by side", "type": "number", "start": 4, "low": 1, "high": 40, "step": 1},
		{"key": "empty", "title": "Empty boxes more", "type": "number", "start": 0, "low": 0, "high": 200, "step": 1},
		{"key": "side", "title": "Size of a box", "type": "number", "start": 64, "low": 16, "high": 400, "step": 2},
		{"key": "list", "title": "Filled from a list", "type": "one", "start": "", "values": "Array", "tip": "Value of the game that is a list: @export var bag: Array = []. The lines above are then only the look"},
	]},
	"choices": {"title": "One of several", "fields": [
		{"key": "lines", "title": "One in a line", "type": "long", "start": "heart | Easy | Enjoy the story.\n* shield | Normal | A balanced challenge.\nsword | Hard | Every mistake is costly.", "lines": true, "tip": "icon | name | text below it\n* at the start: chosen at first"},
		{"key": "below", "title": "Below each other", "type": "flag", "start": true},
	]},
	"slider": {"title": "Slider", "fields": [
		VALUE,
		{"key": "text", "title": "Name", "type": "text", "start": "Sound"},
		{"key": "amount", "title": "At first", "type": "number", "start": 70, "low": -100000, "high": 100000, "step": 1},
		{"key": "least", "title": "Lowest", "type": "number", "start": 0, "low": -100000, "high": 100000, "step": 1},
		{"key": "most", "title": "Highest", "type": "number", "start": 100, "low": -100000, "high": 100000, "step": 1},
		{"key": "unit", "title": "Unit", "type": "text", "start": ""},
	]},
	"tick": {"title": "Checkbox", "fields": [{"key": "text", "title": "Text", "type": "text", "start": "Option"}, {"key": "on", "title": "On at first", "type": "flag", "start": false}]},
	"list": {"title": "Drop-down list", "fields": [{"key": "lines", "title": "One in a line", "type": "long", "start": "First\nSecond\nThird"}]},
	"entry": {"title": "Text field", "fields": [{"key": "text", "title": "Shown when empty", "type": "text", "start": "Type here"}]},
	"picture": {"title": "Picture", "fields": [
		{"key": "icon", "title": "Picture", "type": "icon", "start": Icons_ + "castle.svg"},
		{"key": "side", "title": "Size", "type": "number", "start": 64, "low": 4, "high": 2000, "step": 2},
		{"key": "times", "title": "How many", "type": "number", "start": 1, "low": 1, "high": 30, "step": 1, "tip": "Three stars, five hearts..."},
		{"key": "box", "title": "In a box", "type": "one", "start": "", "records": "kit_boxes", "none": "None"},
	]},
	"line": {"title": "Line", "fields": []},
	"space": {"title": "Space", "fields": [{"key": "side", "title": "Size", "type": "number", "start": 0, "low": 0, "high": 1000, "step": 1, "tip": "0: takes all the room there is and pushes the others away"}]},
	"part": {"title": "A part of the kit", "fields": [{"key": "part", "title": "Which one", "type": "one", "start": "health_bar", "parts": true, "tip": "Every part and panel of the UI Kit and those you saved"}]},
	"box": {"title": "Box with others in it", "holds": true, "fields": [
		{"key": "flow", "title": "Contents stand", "type": "choice", "start": "row", "options": FLOWS, "again": true},
		{"key": "columns", "title": "Columns", "type": "number", "start": 2, "low": 1, "high": 30, "step": 1, "only": ["flow", ["grid"]]},
		{"key": "style", "title": "Its box", "type": "one", "start": "", "records": "kit_boxes", "none": "None"},
		{"key": "gap", "title": "Space between", "type": "number", "start": -1, "low": -1, "high": 200, "step": 1, "tip": "-1: as the theme"},
		{"key": "align", "title": "Contents are", "type": "choice", "start": "start", "options": {"start": "at the start", "center": "in the middle", "end": "at the end"}},
	]},
}
const VALUE_PAYS := {"key": "value_name", "title": "Paid with", "type": "one", "start": "", "values": true, "only": ["as", ["buy"]]}

## The blocks the Panel Maker offers. Own ones are made there with "Keep as a block".
const BLOCKS := {
	"file": "kit_blocks", "title": "Blocks",
	"about": "Building blocks of the Panel Maker. To add one: set a block up in the maker and press \"Keep as a block\"; it can hold others.",
	"first": {
		"text": {"name": "Text", "make": "text", "engine_icon": "Label"},
		"title": {"name": "Title", "make": "text", "engine_icon": "Label", "start": {"text": "Title", "style": "Title", "align": "center"}},
		"heading": {"name": "Heading", "make": "heading", "engine_icon": "HSeparator"},
		"row": {"name": "Row with a box", "make": "row", "engine_icon": "ItemList"},
		"pair": {"name": "Name and value", "make": "pair", "engine_icon": "HSplitContainer"},
		"counter": {"name": "Number", "make": "counter", "engine_icon": "SpinBox"},
		"bar": {"name": "Bar", "make": "bar", "engine_icon": "ProgressBar"},
		"level": {"name": "Level and bar", "make": "bar", "engine_icon": "ProgressBar", "start": {"level": true, "style": "ExperienceBar", "amount": 45, "node": "Experience"}},
		"button": {"name": "Button", "make": "button", "engine_icon": "Button"},
		"buttons": {"name": "Buttons", "make": "buttons", "engine_icon": "HBoxContainer"},
		"boxes": {"name": "Item boxes", "make": "boxes", "engine_icon": "GridContainer"},
		"shop": {"name": "Things to buy", "make": "boxes", "engine_icon": "GridContainer", "start": {"as": "buy", "value_name": "gold", "side": 84, "lines": "sword | Sword | 50\nshield | Shield | 60\nheart | Potion | 15"}},
		"choices": {"name": "One of several", "make": "choices", "engine_icon": "ButtonGroup"},
		"slider": {"name": "Slider", "make": "slider", "engine_icon": "HSlider"},
		"tick": {"name": "Checkbox", "make": "tick", "engine_icon": "CheckBox"},
		"list": {"name": "Drop-down", "make": "list", "engine_icon": "OptionButton"},
		"entry": {"name": "Text field", "make": "entry", "engine_icon": "LineEdit"},
		"picture": {"name": "Picture", "make": "picture", "engine_icon": "TextureRect"},
		"stars": {"name": "Stars", "make": "picture", "engine_icon": "Favorites", "start": {"icon": Icons_ + "star.svg", "side": 48, "times": 3, "node": "Stars", "fills": "center"}},
		"line": {"name": "Line", "make": "line", "engine_icon": "HSeparator"},
		"space": {"name": "Space", "make": "space", "engine_icon": "Control"},
		"part": {"name": "Part of the kit", "make": "part", "engine_icon": "PackedScene"},
		"box": {"name": "Box for others", "make": "box", "engine_icon": "PanelContainer"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "make", "title": "Made as", "type": "one", "start": "text", "makers": true},
		{"key": "engine_icon", "title": "Small icon", "type": "text", "start": "Control", "tip": "Name of an icon of Godot"},
	],
}


# --- Designs ------------------------------------------------------------------


static func new_design(kind: String) -> Dictionary:
	var design := {"kind": kind, "name": MadeLists.title(KINDS, kind), "title": "Title", "blocks": []}
	for column: Dictionary in KINDS["columns"]:
		if column["key"] != "about":
			design[column["key"]] = MadeLists.value(KINDS, kind, column["key"])
	# A kind made with "Keep as a kind of panel" brings its blocks.
	design["blocks"] = MadeLists.record(KINDS, kind).get("blocks", []).duplicate(true)
	return design


## A setting of the panel; what the kinds say if the design is older than the setting.
static func setting(design: Dictionary, key: String) -> Variant:
	return design[key] if design.has(key) else MadeLists.column_of(KINDS, key).get("start")


static func new_block(key: String) -> Dictionary:
	var made: String = MadeLists.value(BLOCKS, key, "make")
	var block := {"make": made}
	var start: Dictionary = MadeLists.record(BLOCKS, key).get("start", {}).duplicate(true)
	block.merge(start, true)
	if MAKERS[made].get("holds", false) and not block.has("blocks"):
		block["blocks"] = []
	return block


static func fields_of(made: String) -> Array:
	return MAKERS[made]["fields"] + COMMON


## A field of a block; its start if the block says nothing.
static func field(block: Dictionary, key: String) -> Variant:
	if block.has(key):
		return block[key]
	for column: Dictionary in fields_of(block["make"]):
		if column["key"] == key:
			return column["start"]
	return null


## What a block is called in the list of the maker.
static func title_of(block: Dictionary) -> String:
	var title: String = MAKERS[block["make"]]["title"]
	for key: String in ["node", "text", "part", "lines"]:
		if key == "part" and block["make"] == "part":
			return P.title_of(str(field(block, "part")))
		var text := str(block.get(key, "")).get_slice("\n", 0).strip_edges()
		if text:
			return "%s: %s" % [title, text.left(28)]
	return title


## Lines "icon | name | number" as [chosen, icon, name, third]
static func lines_of(text: String) -> Array:
	var result := []
	for line in text.split("\n", false):
		var chosen := line.strip_edges().begins_with("*")
		var cells := Array(line.strip_edges().trim_prefix("*").split("|")).map(func(each: String) -> String: return each.strip_edges())
		if cells.size() == 1:
			cells = ["", cells[0]]
		result.append([chosen, cells[0], cells[1], cells[2] if cells.size() > 2 else ""])
	return result


## An icon by the name it has in the Icon tab, or by its file.
static func icon_named(text: String) -> Texture2D:
	if text.is_empty():
		return null
	if text.begins_with("res://") or text.begins_with("uid://"):
		return load(text) as Texture2D if ResourceLoader.exists(text) else null
	for folder: String in MadeLists.records(Lists.ICON_FOLDERS):
		for type in [".svg", ".png", ".webp"]:
			var file: String = str(MadeLists.value(Lists.ICON_FOLDERS, folder, "folder")).trim_suffix("/") + "/" + text + type
			if ResourceLoader.exists(file):
				return load(file) as Texture2D
	return null


## A ready-made panel as a design, if it is one of those made of rows, a card or boxes; empty for the others.
static func from_ready(key: String) -> Dictionary:
	if not T.SPECS.has(key):
		return {}
	var spec: Dictionary = T.SPECS[key]
	var kind := "window"
	if spec["kind"] == "card":
		kind = "question" if spec.get("shade", false) else ("message" if spec.get("bottom", false) else "card")
	var design := new_design(kind)
	# The kinds can have been changed; what the panel needs is said here.
	design.merge({"name": MadeLists.title(Lists.PANELS, key), "title": spec["title"], "bar": spec["kind"] != "card", "width": spec.get("width", 520 if spec.get("column", false) else (320 if spec["kind"] == "card" else 90 * spec.get("columns", 4) + 30)), "scroll": 0}, true)
	if spec.has("hotkey"):
		design["hotkey"] = OS.get_keycode_string(spec["hotkey"])
	if spec.get("bottom", false):
		design["place"] = "bottom"
	var blocks: Array = design["blocks"]
	if spec["kind"] == "card":
		_card_blocks(spec, blocks)
	if spec.get("top", ""):
		blocks.append({"make": "text", "text": spec["top"], "style": "Accent"})
	if spec["kind"] == "rows":
		design["scroll"] = spec.get("scroll", 0)
		for info: Dictionary in spec["rows"]:
			blocks.append(_row_block(info))
	if spec["kind"] == "grid":
		var lines := PackedStringArray()
		var empty := 0
		for item: Array in spec["items"]:
			if item[1]:
				lines.append("%s | %s | %s" % item)
			else:
				empty += 1
		if spec.has("value"):
			blocks.append({"make": "counter", "value_name": spec["value"], "text": str(spec["unit"]).capitalize(), "amount": 1000})
		blocks.append({"make": "boxes", "lines": "\n".join(lines), "as": "items" if spec.get("loot", false) else "buy", "value_name": spec.get("value", ""), "columns": spec.get("columns", 4), "empty": empty, "side": 64 if spec.get("loot", false) else 80})
	if spec.get("buttons", []):
		var names := PackedStringArray()
		for button: Array in spec["buttons"]:
			names.append(("* " if button[1] else "") + button[0])
		blocks.append({"make": "buttons", "lines": "\n".join(names), "below": spec.get("column", false), "closes": spec.get("close", false) or spec.get("column", false)})
	return design


static func _card_blocks(spec: Dictionary, blocks: Array) -> void:
	var top := {"make": "box", "flow": "row", "align": "center", "blocks": []}
	if spec.get("icon", ""):
		top["blocks"].append({"make": "picture", "icon": Icons_ + spec["icon"] + ".svg", "side": 56})
	top["blocks"].append({"make": "text", "text": spec["title"], "style": "Title"})
	if spec.get("tag", ""):
		top["blocks"].append({"make": "text", "text": spec["tag"], "style": "Accent"})
	blocks.append(top)
	if spec.get("stars", 0):
		blocks.append({"make": "picture", "icon": Icons_ + "star.svg", "side": 48, "times": spec["stars"], "node": "Stars", "fills": "center"})
	if spec.get("text", ""):
		blocks.append({"make": "text", "text": spec["text"], "wrap": true, "align": "left" if spec.get("column", false) else "center"})
	if spec.get("field", ""):
		blocks.append({"make": "entry", "text": spec["field"], "node": "Entry"})
	for pair: Array in spec.get("rows", []):
		blocks.append({"make": "pair", "text": pair[0], "value": pair[1]})


static func _row_block(info: Dictionary) -> Dictionary:
	var block := {"make": "row", "text": info.get("title", "")}
	if info.has("color"):
		block["flag"] = Color(info["color"])
	elif info.get("icon", ""):
		block["icon"] = Icons_ + info["icon"] + ".svg"
	for key: String in ["sub", "value", "bar", "tag"]:
		if info.has(key):
			block[key] = info[key]
	if info.has("variation"):
		block["bar_style"] = info["variation"]
	var buttons: Array = info.get("buttons", [info["button"]] if info.get("button", "") else [])
	if buttons:
		block["buttons"] = ", ".join(PackedStringArray(buttons))
	return block


# --- Building -----------------------------------------------------------------


## The nodes of a design. made: filled with node -> block, for the preview (may be left out).
static func build(design: Dictionary, made := {}) -> Control:
	var inside := _flow(setting(design, "flow"), setting(design, "columns"), setting(design, "gap"), "Content")
	inside.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var root_name := P._ascii(str(design.get("name", "Panel")))
	var contents: Control = inside
	if setting(design, "scroll") > 0:
		var scroll := ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.custom_minimum_size.y = setting(design, "scroll")
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(inside)
		contents = scroll
	if setting(design, "bar"):
		contents = _with_title(design, contents)
	var panel: Control = contents
	var box: String = setting(design, "box")
	var opens: bool = setting(design, "opens")
	if box or opens and setting(design, "dark").a <= 0.0 or setting(design, "bar"):
		# The script of a window needs a panel to stand on.
		var shell := PanelContainer.new()
		if box:
			shell.theme_type_variation = _variation(ThemeLists.type_of(box), "PanelContainer")
		else:
			shell.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		shell.add_child(contents)
		panel = shell
	panel.custom_minimum_size = Vector2(setting(design, "width"), setting(design, "height"))
	var root := panel
	var dark: Color = setting(design, "dark")
	var place: String = setting(design, "place")
	if dark.a > 0.0:
		var dim := PanelContainer.new()
		var shade := StyleBoxFlat.new()
		shade.bg_color = dark
		dim.add_theme_stylebox_override("panel", shade)
		var center := CenterContainer.new()
		center.name = "Center"
		dim.add_child(center)
		panel.name = "Card"
		center.add_child(panel)
		root = dim
		place = "full"
	root.name = root_name
	if opens:
		root.set_script(P.Window_)
		root.set("draggable", setting(design, "drag") and setting(design, "bar"))
		root.set("open_effect", maxi(EFFECTS.keys().find(setting(design, "effect")), 0))
		root.set("duration", setting(design, "time"))
		root.set("start_closed", setting(design, "closed"))
		root.set("hotkey", OS.find_keycode_from_string(str(setting(design, "hotkey"))) if setting(design, "hotkey") else KEY_NONE)
	for block: Dictionary in design["blocks"]:
		_add(inside, block, root, made)
	if PRESETS.has(place):
		P._place(root, PRESETS[place], 0.0 if place == "full" else setting(design, "edge"))
	root.set_meta(META, design.duplicate(true))
	return root


static func _with_title(design: Dictionary, contents: Control) -> Control:
	var column := P._box(true, "Layout")
	var strip := PanelContainer.new()
	strip.name = "TitleBar"
	strip.theme_type_variation = "TitleBar"
	column.add_child(strip)
	var line := P._box(false, "Row")
	strip.add_child(line)
	var icon := MadeLists.as_picture(setting(design, "icon"))
	if icon:
		line.add_child(_picture(icon, 24, "Icon"))
	var label := P._label(str(design.get("title", "")), "Title", "Title")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	if setting(design, "close"):
		var close := P._button("×", "FlatButton", "Close")
		close.tooltip_text = "Close"
		line.add_child(close)
	column.add_child(contents)
	return column


## Has the panel the script of a window?
static func _closes(root: Control) -> bool:
	return root.get_script() == P.Window_


## A style that is the ordinary one of its kind is not written on the node.
static func _variation(type: String, base: String) -> String:
	return "" if type == base else type


static func _flow(flow: String, columns: int, gap: float, name: String) -> Container:
	var box: Container
	match flow:
		"row":
			box = HBoxContainer.new()
		"wrap":
			box = HFlowContainer.new()
		"grid":
			box = GridContainer.new()
			box.columns = maxi(columns, 1)
		_:
			box = VBoxContainer.new()
	box.name = name
	if gap >= 0.0:
		for item: String in (["h_separation", "v_separation"] if flow in ["wrap", "grid"] else ["separation"]):
			box.add_theme_constant_override(item, int(gap))
	return box


static func _picture(picture: Texture2D, side: float, name: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = name
	rect.texture = picture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * side
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


static func _add(parent: Control, block: Dictionary, root: Control, made: Dictionary) -> void:
	var node := _make(block, root, made)
	if node == null:
		return
	if str(field(block, "node")):
		node.name = P._ascii(str(field(block, "node")))
	match field(block, "fills"):
		"fill":
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		"both":
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			node.size_flags_vertical = Control.SIZE_EXPAND_FILL
		"start":
			node.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		"center":
			node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		"end":
			node.size_flags_horizontal = Control.SIZE_SHRINK_END
	node.custom_minimum_size = node.custom_minimum_size.max(Vector2(field(block, "wide"), field(block, "high")))
	if field(block, "tip"):
		node.tooltip_text = field(block, "tip")
		if node.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			node.mouse_filter = Control.MOUSE_FILTER_PASS
	made[node] = block
	parent.add_child(node, true)


static func _make(block: Dictionary, root: Control, made: Dictionary) -> Control:
	var of := func(key: String) -> Variant: return field(block, key)
	match block["make"]:
		"text":
			var label := _text(of.call("text"), of.call("style"))
			label.horizontal_alignment = {"center": HORIZONTAL_ALIGNMENT_CENTER, "right": HORIZONTAL_ALIGNMENT_RIGHT}.get(of.call("align"), HORIZONTAL_ALIGNMENT_LEFT)
			if of.call("wrap"):
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			return label
		"heading":
			var column := P._box(true, "Section")
			column.add_theme_constant_override("separation", 2)
			column.add_child(_text(of.call("text"), of.call("style"), "Title"))
			column.add_child(HSeparator.new())
			return column
		"row":
			return _row(block)
		"pair":
			var line := P._box(false, P._ascii(of.call("text")))
			var title := P._label(of.call("text"), "Muted", "Name")
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(title)
			line.add_child(_text(of.call("value"), "", "Value"))
			return line
		"counter":
			var pair := P._counter("money", of.call("amount"), P._ascii(of.call("text")), of.call("text"), of.call("rise"))
			pair.get_node("Icon").texture = MadeLists.as_picture(of.call("icon"))
			pair.get_node("Icon").visible = pair.get_node("Icon").texture != null
			pair.set("bound_to", of.call("value_name"))
			return pair
		"bar":
			return _bar(block)
		"button":
			return _button(block, root)
		"buttons":
			var line := P._box(of.call("below"), "Buttons")
			line.alignment = BoxContainer.ALIGNMENT_END
			for info: Array in lines_of(of.call("lines")):
				var button := P._button(info[2], "AccentButton" if info[0] else "")
				_dress(button, icon_named(info[1]))
				button.custom_minimum_size.y = of.call("thick")
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if of.call("closes") and button.name != "Close" and _closes(root):
					button.pressed.connect(Callable(root, "close"), CONNECT_PERSIST)
				line.add_child(button, true)
			return line
		"boxes":
			return _boxes(block)
		"choices":
			return _choices(block)
		"slider":
			var line := P._make("setting_row") as Control
			line.name = P._ascii(of.call("text"))
			line.custom_minimum_size.x = 0
			line.get_node("Name").text = of.call("text")
			line.get_node("Value").text = "%d%s" % [of.call("amount"), of.call("unit")]
			for pair: Array in [["title", "text"], ["min_value", "least"], ["max_value", "most"], ["value", "amount"], ["unit", "unit"], ["bound_to", "value_name"]]:
				line.set(pair[0], of.call(pair[1]))
			line.get_node("Slider").min_value = of.call("least")
			line.get_node("Slider").max_value = of.call("most")
			line.get_node("Slider").value = of.call("amount")
			return line
		"tick":
			var check := CheckBox.new()
			check.name = P._ascii(of.call("text"))
			check.text = of.call("text")
			check.button_pressed = of.call("on")
			return check
		"list":
			var choice := OptionButton.new()
			choice.name = "List"
			for line: String in str(of.call("lines")).split("\n", false):
				choice.add_item(line.strip_edges())
			choice.selected = 0 if choice.item_count else -1
			return choice
		"entry":
			var edit := LineEdit.new()
			edit.name = "Entry"
			edit.placeholder_text = of.call("text")
			return edit
		"picture":
			return _pictures(block)
		"line":
			var line := HSeparator.new()
			line.name = "Line"
			return line
		"space":
			var gap := P._gap()
			if of.call("side") > 0:
				gap.size_flags_horizontal = Control.SIZE_FILL
				gap.size_flags_vertical = Control.SIZE_FILL
				gap.custom_minimum_size = Vector2.ONE * of.call("side")
			return gap
		"part":
			var file := P.file_of(of.call("part"))
			var scene := load(file) as PackedScene if ResourceLoader.exists(file) else null
			if scene == null:
				return P._label("(part not found)", "Muted")
			var part := scene.instantiate() as Control
			part.scene_file_path = ""
			part.remove_meta(META)
			return part
		"box":
			return _nested(block, root, made)
	return null


## A text; with {gold} in it, it follows the value.
static func _text(text: String, style := "", name := "") -> Label:
	var label := P._label(text, ThemeLists.type_of(style) if style else "", name)
	if RegEx.create_from_string("\\{\\w+\\}").search(text):
		P._give(label, "bound_text", {"template": text})
	return label


static func _dress(button: Button, icon: Texture2D, most := 22) -> void:
	if icon:
		button.icon = icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", most)


static func _button(block: Dictionary, root: Control) -> Button:
	var text: String = field(block, "text")
	var style: String = field(block, "style")
	var button := P._button(text, _variation(ThemeLists.type_of(style), "Button") if style else "")
	_dress(button, MadeLists.as_picture(field(block, "icon")))
	if text.is_empty():
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(44, 36)
	var does: String = field(block, "does")
	if does == "close" and _closes(root):
		button.pressed.connect(Callable(root, "close"), CONNECT_PERSIST)
	elif does.is_valid_int():
		P._give(button, "go_button", {"does": int(does), "scene": field(block, "scene"), "value_name": field(block, "value_name"), "amount": float(field(block, "amount")), "slot": int(field(block, "slot"))})
	return button


static func _row(block: Dictionary) -> Control:
	var info := {"title": field(block, "text"), "sub": field(block, "sub"), "value": "", "tag": field(block, "tag")}
	if field(block, "bar") >= 0:
		info["bar"] = field(block, "bar")
		info["variation"] = _variation(ThemeLists.type_of(field(block, "bar_style")), "ProgressBar") if field(block, "bar_style") else ""
	info["buttons"] = Array(str(field(block, "buttons")).split(",", false)).map(func(each: String) -> String: return each.strip_edges())
	var row := T.row(info)
	var line := row.get_child(0)
	var first: Control
	if field(block, "flag").a > 0.0:
		first = T.flag("#" + field(block, "flag").to_html(false))
	elif MadeLists.as_picture(field(block, "icon")):
		first = _picture(MadeLists.as_picture(field(block, "icon")), 26, "Icon")
	if first:
		line.add_child(first)
		line.move_child(first, 0)
	if field(block, "value"):
		var value := _text(field(block, "value"), "", "Value")
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(value)
		line.move_child(value, line.get_node("Bar").get_index() + 1 if line.has_node("Bar") else line.get_node("Texts").get_index() + 1)
	var box: String = field(block, "box")
	if box:
		row.theme_type_variation = _variation(ThemeLists.type_of(box), "PanelContainer")
	else:
		row.theme_type_variation = ""
		row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	return row


static func _bar(block: Dictionary) -> Control:
	var level: bool = field(block, "level")
	var line := P._make("experience_bar" if level else "health_bar") as Control
	line.name = "Experience" if level else (P._ascii(str(field(block, "value_name"))) if field(block, "value_name") else "Bar")
	line.custom_minimum_size.x = 0
	if not level:
		var picture := MadeLists.as_picture(field(block, "icon"))
		if picture:
			line.get_node("Icon").texture = picture
		else:
			var icon := line.get_node("Icon")
			line.remove_child(icon)
			icon.free()
	var bar := line.get_node("Bar") as ProgressBar
	bar.theme_type_variation = _variation(ThemeLists.type_of(field(block, "style")), "ProgressBar") if field(block, "style") else ""
	bar.custom_minimum_size.y = field(block, "thick")
	bar.max_value = field(block, "most")
	bar.value = field(block, "amount")
	var words := str(field(block, "text"))
	bar.get_node("Text").text = words.format({"value": field(block, "amount"), "max": field(block, "most"), "percent": roundi(100.0 * field(block, "amount") / maxf(field(block, "most"), 1.0))})
	for pair: Array in [["max_value", float(field(block, "most"))], ["value", float(field(block, "amount"))], ["text_format", words], ["bound_to", field(block, "value_name")]]:
		line.set(pair[0], pair[1])
	return line


static func _pictures(block: Dictionary) -> Control:
	var picture := MadeLists.as_picture(field(block, "icon"))
	var side: float = field(block, "side")
	var shown: Control
	if field(block, "times") > 1:
		shown = P._box(false, "Pictures")
		shown.alignment = BoxContainer.ALIGNMENT_CENTER
		for at in int(field(block, "times")):
			shown.add_child(_picture(picture, side, "Picture%d" % (at + 1)))
	else:
		shown = _picture(picture, side, "Picture")
	if field(block, "box"):
		var frame := PanelContainer.new()
		frame.name = "Frame"
		frame.theme_type_variation = _variation(ThemeLists.type_of(field(block, "box")), "PanelContainer")
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		frame.add_child(shown)
		return frame
	return shown


static func _boxes(block: Dictionary) -> Control:
	var grid := GridContainer.new()
	grid.name = "Boxes"
	grid.columns = maxi(field(block, "columns"), 1)
	P._give(grid, "list", {"bound_to": field(block, "list")})
	var side := Vector2.ONE * float(field(block, "side"))
	var used := {}
	for info: Array in lines_of(field(block, "lines")):
		var icon := icon_named(info[1])
		var slot: Button
		if field(block, "as") == "items":
			slot = P._make("item_slot") as Button
			var count: int = maxi(info[3].to_int(), 1)
			slot.set("picture", icon)
			slot.set("count", count)
			slot.set("item_name", info[2])
			slot.get_node("Count").text = str(count)
			slot.get_node("Count").visible = count > 1
		else:
			slot = P._button("", "Slot")
			_dress(slot, icon, 400)
			slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if field(block, "as") == "buy":
				slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				P._give(slot, "cost_button", {"title": info[2], "cost": info[3].to_int(), "text_format": "{title}\n{cost} " + str(field(block, "value_name")), "cost_value": field(block, "value_name")})
				slot.text = "%s\n%s %s" % [info[2], info[3], field(block, "value_name")]
			else:
				slot.tooltip_text = info[2]
		slot.name = P._ascii(info[2])
		slot.custom_minimum_size = side
		grid.add_child(slot, true)
	for at in int(field(block, "empty")):
		var slot := P._make("empty_slot") as Button
		slot.name = "Empty%d" % (at + 1)
		slot.custom_minimum_size = side
		grid.add_child(slot, true)
	return grid


static func _choices(block: Dictionary) -> Control:
	var box := P._box(field(block, "below"), "Choices")
	var group := ButtonGroup.new()
	for info: Array in lines_of(field(block, "lines")):
		var choice := P._button(info[2] + ("\n" + info[3] if info[3] else ""), "", P._ascii(info[2]))
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = info[0]
		_dress(choice, icon_named(info[1]), 28)
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.custom_minimum_size.y = 52 if info[3] else 36
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(choice, true)
	return box


static func _nested(block: Dictionary, root: Control, made: Dictionary) -> Control:
	var inside := _flow(field(block, "flow"), field(block, "columns"), field(block, "gap"), "Content" if field(block, "style") else "Group")
	if inside is BoxContainer or inside is FlowContainer:
		inside.set("alignment", {"center": 1, "end": 2}.get(field(block, "align"), 0))
	for each: Dictionary in block.get("blocks", []):
		_add(inside, each, root, made)
	if not field(block, "style"):
		return inside
	var panel := PanelContainer.new()
	panel.name = "Box"
	panel.theme_type_variation = _variation(ThemeLists.type_of(field(block, "style")), "PanelContainer")
	panel.add_child(inside)
	return panel
