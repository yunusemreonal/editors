@tool
## What the Definitions window of the UI Kit shows.
extends "definition_source.gd"

const Lists = preload("kit_lists.gd")
const ThemeLists = preload("theme_lists.gd")
const Shapes = preload("icon_shapes.gd")
const Blocks = preload("panel_blocks.gd")
const Parts = preload("kit_parts.gd")
const Change = preload("kit_change.gd")
const ThemeMaker = preload("theme_maker.gd")
const Store_ = preload("scripts/store.gd")


func editor() -> String:
	return "UI Kit"


func lists() -> Array[Dictionary]:
	return [
		Lists.TABS, Lists.GROUPS, Lists.PARTS, Lists.FOLDERS, Lists.PANELS, Blocks.KINDS, Blocks.BLOCKS,
		ThemeLists.themes(), ThemeLists.COLORS, ThemeLists.NUMBERS, ThemeLists.LETTERS, ThemeLists.TEXTS, ThemeLists.BOXES, ThemeLists.BUTTONS, ThemeLists.BARS, ThemeLists.FRAMES, ThemeLists.EXTRAS,
		Shapes.SHAPES, Shapes.STYLES, Shapes.BACKS, Shapes.COLORS, Lists.ICON_FOLDERS, Lists.PALETTES, Lists.CANVASES,
		Lists.SCENES, Lists.SCREENS, Lists.EVENTS, Lists.ACTIONS,
	]


func things_for(column: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var add := func(key: String, title: String) -> void: result.append({"key": key, "title": title, "group": "", "icon": null})
	if column.get("paints", false):
		add.call("", "Its own color")
		var paints := ThemeLists.paints()
		for key: String in paints:
			add.call(key, paints[key])
		return result
	if column.has("values"):
		add.call("", "None")
		for value in Store_.list():
			if column["values"] is bool or type_string(typeof(value.get("value"))) == column["values"]:
				add.call(value["name"], value["title"])
		return result
	if column.get("parts", false):
		for list: Dictionary in [Lists.PARTS, Lists.PANELS]:
			for key: String in MadeLists.records(list):
				add.call(key, MadeLists.title(list, key))
		for kind: String in Parts.MINE_KINDS:
			for file in Parts.mine_all(kind):
				add.call(file, Parts.title_of(file) + "  (yours)")
		return result
	if column.get("makers", false):
		for key: String in Blocks.MAKERS:
			add.call(key, Blocks.MAKERS[key]["title"])
		return result
	return super(column)


## The copy of a part shows the same scene until it gets its own.
func duplicated(list: Dictionary, from: String, copy: Dictionary) -> void:
	if list["file"] in [Lists.PARTS["file"], Lists.PANELS["file"]]:
		copy["scene"] = Parts.file_of(from)


# --- Templates ----------------------------------------------------------------


func templates() -> Array[Dictionary]:
	return [
		{"title": "Survival game", "note": "Bars for hunger, thirst, stamina and temperature, their parts, a \"Danger\" button and a camp panel.", "lists": {
			"kit_bars": {
				"hunger_bar": {"name": "Hunger", "own": Color("#c98a3a")}, "thirst_bar": {"name": "Thirst", "own": Color("#3b8fd1")},
				"stamina_bar": {"name": "Stamina", "own": Color("#5fae4a")}, "cold_bar": {"name": "Temperature", "own": Color("#8fd0e0")}},
			"kit_buttons": {"danger_button": {"name": "Danger", "color": "", "own": Color("#a8322a"), "text": "", "text_own": Color.WHITE}},
			"kit_groups": {"survival": {"name": "Survival", "tab": "part"}},
			"kit_folders": {"survival": {"name": "Survival", "icon": Lists.P + "house.svg", "about": "Staying alive: hunger, camp, storm warnings.", "values": "Hunger = 80\nThirst = 70\nStamina = 100\nWood = 0", "panels": ["inventory", "chest", "blacksmith", "alerts", "death_screen", "pause_menu"]}},
		}, "make": _make_survival},
		{"title": "Magic and fantasy", "note": "Mana and shield bars, a magic color with button and text, rarity colors for texts, two themes.", "lists": {
			"kit_colors": {"magic": {"name": "Magic", "start": Color("#8a63e0")}},
			"kit_bars": {"mana_bar": {"name": "Mana", "own": Color("#3b6fd1")}, "shield_bar": {"name": "Shield", "own": Color("#b9c4cf")}},
			"kit_buttons": {"magic_button": {"name": "Magic", "color": "magic", "text": "", "text_own": Color.WHITE}},
			"kit_texts": {"rare": {"name": "Rare", "color": "", "own": Color("#5aa0ff")}, "epic": {"name": "Epic", "color": "magic"}, "legendary": {"name": "Legendary", "color": "", "own": Color("#f0a030"), "outline": 3}},
			"kit_themes": {
				"dark_magic": _theme("Dark magic", "#17121f", "#a77bf0", {"letters": "serif", "round": 6}),
				"forest": _theme("Forest", "#1b2a1e", "#d9c65a", {"letters": "serif", "round": 4})},
		}},
		{"title": "More themes", "note": "Horror, candy, night city, terminal, desert and ice.", "lists": {"kit_themes": {
			"horror": _theme("Horror", "#120e0e", "#a31f1f", {"letters": "serif", "round": 0, "edge_width": 1, "opacity": 92}),
			"candy": _theme("Candy", "#ffe9f1", "#d6336c", {"letters": "plain", "round": 18, "edge_width": 4, "shadow": 6}),
			"night_city": _theme("Night city", "#0f0b24", "#ff3fa4", {"letters": "narrow", "round": 2, "edge_width": 2, "opacity": 86}),
			"terminal": _theme("Terminal", "#071208", "#3dff6e", {"letters": "typewriter", "round": 0, "edge_width": 1, "shadow": 0}),
			"desert": _theme("Desert", "#f0dfb8", "#a8481f", {"letters": "serif", "round": 3}),
			"ice": _theme("Ice", "#e6f3f8", "#1f7fb0", {"letters": "plain", "round": 10, "edge_width": 2})}}},
		{"title": "Phones and televisions", "note": "Screens of phones held upright and sideways, tablets and a television with a free edge.", "lists": {"kit_screens": {
			"phone_wide": {"name": "Phone sideways, notch", "width": 1404, "height": 648, "edge": 28}, "tablet": {"name": "Tablet", "width": 1152, "height": 768},
			"tablet_up": {"name": "Tablet upright", "width": 1152, "height": 1536}, "television": {"name": "Television", "width": 1152, "height": 648, "edge": 30}}}},
		{"title": "Pixel art", "note": "Well-known small palettes and more drawing sizes.", "lists": {
			"kit_palettes": {
				"handheld": {"name": "Four greens", "colors": _colors("0f380f 306230 8bac0f 9bbc0f")},
				"sixteen": {"name": "Sixteen", "colors": _colors("000000 1d2b53 7e2553 008751 ab5236 5f574f c2c3c7 fff1e8 ff004d ffa300 ffec27 00e436 29adff 83769c ff77a8 ffccaa")},
				"earth": {"name": "Earth", "colors": _colors("2b1d14 4a3222 6d4a2f 94683f b98a57 d9b17c efd6a8 3b4a2a 5c7038 87994c b8c46e 2e4a52 4f7a80 86b0ae")},
				"metal": {"name": "Metal", "colors": _colors("14181c 262d34 3c4650 57646f 788692 9daab4 c6cfd5 eef2f4 6b3d22 a0602f d39049 f3c77c")}},
			"kit_canvases": {"icon_8": {"name": "8 × 8", "width": 8, "height": 8}, "icon_20": {"name": "20 × 20", "width": 20, "height": 20}, "icon_40": {"name": "40 × 40", "width": 40, "height": 40}, "tall": {"name": "16 × 32", "width": 16, "height": 32}, "big": {"name": "128 × 128", "width": 128, "height": 128}}}},
		{"title": "Shapes for adventures", "note": "Potion, scroll, sword, axe, bow, ring, crown, key and simple signs (plus, arrow, lock, coin) for the Icon Maker.", "lists": {"kit_shapes": _adventure_shapes()}},
	]


static func _theme(title: String, back: String, accent: String, more: Dictionary) -> Dictionary:
	var look := ThemeMaker.from_colors(Color(back), Color(accent), {"font": "", "pixel": 0, "opacity": 96, "edge_width": 2, "round": 4, "shadow": 8, "text_size": 21})
	look.merge(more, true)
	look["name"] = title
	return look


static func _colors(text: String) -> Array:
	return Array(text.split(" ")).map(func(code: String) -> Color: return Color(code))


static func _adventure_shapes() -> Dictionary:
	var shape := func(title: String, body: String, group := "Adventure") -> Dictionary: return {"name": title, "body": body, "group": group}
	return {
		"potion": shape.call("Potion", "<path d='M26 8h12v12c10 3 16 11 16 20 0 11-9 18-22 18S10 51 10 40c0-9 6-17 16-20z' fill='#e6eef2'/><path d='M13 38h38c1 11-7 17-19 17S12 49 13 38z' fill='{m}' stroke='none'/><path d='M18 42c1 5 4 8 8 9' fill='none' stroke='{l}' stroke-width='3'/><path d='M24 5h16v7H24z' fill='{s}'/>"),
		"scroll": shape.call("Scroll", "<path d='M14 12h32v40H14z' fill='{l}'/><path d='M20 22h20M20 29h20M20 36h14' fill='none' stroke='{d}' stroke-width='2.5'/><path d='M8 8h40c5 0 5 9 0 9H14c-1-5-3-7-6-9zM16 47h34c6 0 6 10 0 10H20c-5 0-6-5-4-10z' fill='{m}'/>"),
		"blade": shape.call("Sword", "<path d='M52 6l4 4-4 12-24 24-10-10 24-24z' fill='{m}'/><path d='M52 6l-26 38-8-8 24-24z' fill='{l}' stroke='none'/><path d='M52 6l4 4-4 12-24 24-10-10 24-24z' fill='none'/><path d='M12 34l18 18-5 5-18-18z' fill='{s}'/><path d='M14 44l6 6-9 9-6-6z' fill='{sd}'/>"),
		"axe": shape.call("Axe", "<path d='M40 10l6 5-28 44-7-5z' fill='{s}'/><path d='M34 8c10-6 20 0 24 14-6-2-12 0-16 8L28 20z' fill='{m}'/><path d='M34 8c10-6 20 0 24 14-3-1-6-1-9 0-2-7-8-12-15-14z' fill='{l}' stroke='none'/>"),
		"bow": shape.call("Bow", "<path d='M14 6c34 4 44 14 44 44' fill='none' stroke='{o}' stroke-width='11'/><path d='M14 6c34 4 44 14 44 44' fill='none' stroke='{m}' stroke-width='5'/><path d='M14 6L30 34 58 50' fill='none' stroke='{l}' stroke-width='2'/><path d='M8 56L46 18' fill='none' stroke='{o}' stroke-width='6'/><path d='M8 56L46 18' fill='none' stroke='{s}' stroke-width='2.5'/><path d='M57 7l-4 16-12-12z' fill='{l}'/>"),
		"ring": shape.call("Ring", "<circle cx='32' cy='40' r='18' fill='none' stroke='{o}' stroke-width='13'/><circle cx='32' cy='40' r='18' fill='none' stroke='{m}' stroke-width='7'/><path d='M22 14l5-7h10l5 7-10 12z' fill='{s}'/><path d='M27 7l5 7 5-7z' fill='{sl}' stroke='none'/>"),
		"crown": shape.call("Crown", "<path d='M8 18l12 12L32 10l12 20 12-12-5 32H13z' fill='{m}'/><path d='M13 42h38l-1 8H14z' fill='{d}'/><circle cx='32' cy='36' r='4' fill='{s}'/>"),
		"key_big": shape.call("Key", "<path d='M42 26l-26 26 4 4 6-3 1-6 6-1 1-6 12-10z' fill='{m}'/><circle cx='42' cy='22' r='15' fill='{m}'/><circle cx='45' cy='19' r='5' fill='{o}'/><path d='M31 18c2-5 6-8 10-8' fill='none' stroke='{l}' stroke-width='3'/>"),
		"plus": shape.call("Plus", "<path d='M24 8h16v16h16v16H40v16H24V40H8V24h16z' fill='{m}'/>", "Signs"),
		"arrow_up": shape.call("Arrow up", "<path d='M32 6l24 26H42v26H22V32H8z' fill='{m}'/>", "Signs"),
		"lock": shape.call("Lock", "<path d='M20 28V20c0-16 24-16 24 0v8' fill='none' stroke='{o}' stroke-width='10'/><path d='M20 28V20c0-16 24-16 24 0v8' fill='none' stroke='{l}' stroke-width='5'/><path d='M12 28h40v28H12z' fill='{m}'/><circle cx='32' cy='40' r='4' fill='{o}'/><path d='M32 40v8' fill='none'/>", "Signs"),
		"coin": shape.call("Coin", "<circle cx='32' cy='32' r='24' fill='{m}'/><circle cx='32' cy='32' r='16' fill='{d}'/><path d='M32 22v20M27 27h8M27 37h10' fill='none' stroke='{l}' stroke-width='4'/>", "Signs"),
	}


## Parts and a panel that use the styles of the template.
func _make_survival() -> int:
	var made := 0
	for info: Array in [["hunger", "Hunger", "hunger_bar", "wheat"], ["thirst", "Thirst", "thirst_bar", "flask"], ["stamina", "Stamina", "stamina_bar", "lightning"]]:
		if MadeLists.has(Lists.PARTS, info[0]):
			continue
		var design := Blocks.new_design("part")
		design["name"] = info[1]
		design["blocks"] = [{"make": "bar", "style": info[2], "icon": Lists.P + info[3] + ".svg", "node": info[1], "wide": 220}]
		var file := save_design(design, "part")
		if file:
			Change.put(Lists.PARTS, {"name": info[1], "about": "%s bar" % info[1], "group": "survival", "scene": file}, info[0])
			made += 1
	return made


## Builds a design and saves it as an own part or panel; returns its file.
static func save_design(design: Dictionary, kind: String, folder := "") -> String:
	var node := Blocks.build(design)
	var file := Parts.save_mine(node, kind, str(design["name"]), folder)
	node.free()
	if file:
		if ResourceLoader.has_cached(file):
			ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	return file
