@tool
## Panels of the template folders. Most are built from a few layouts:
## "rows": titled window + rows (icon, name, subtext, value, bar, tag, buttons)
## "card": a card in the middle (large icon, title, text, rows, buttons; can darken the screen)
## "grid": window with boxes (shop, chest, build menu)
## The rest are built by hand below.
extends RefCounted

const P = preload("kit_parts.gd")

## Panel → [name, description]. The folder is set by TEMPLATES (kit_parts.gd).
const PANELS := {
	# General
	"loading_screen": ["Loading screen", "Full screen: loading bar and a tip"],
	"game_over": ["Game over", "You lost: score, try again"],
	"victory_screen": ["Victory screen", "You won: stars, score, continue"],
	"name_entry": ["Name entry", "Asks for the player's name"],
	"difficulty_selection": ["Difficulty selection", "Easy, medium, hard"],
	"controls": ["Controls", "The keys and what they do"],
	"credits": ["Credits", "List of the makers"],
	"high_scores": ["High scores", "The highest scores"],
	"tutorial_tip": ["Tutorial tip", "Guiding box that appears at the top"],
	# Strategy
	"country_panel": ["Country panel", "Flag, ruler, info on the country"],
	"diplomacy_window": ["Diplomacy", "Relations with countries: war, peace, alliance"],
	"army_panel": ["Army panel", "Units, morale, attack / retreat"],
	"recruitment": ["Recruitment", "Buying units with gold"],
	"research_list": ["Research", "Technologies and their progress"],
	"tax_settings": ["Taxes and budget", "Tax sliders, income and expenses"],
	"trade_window": ["Trade", "Prices of goods, buy / sell"],
	"event_log": ["Event log", "List of dated news"],
	"war_status": ["War status", "Strength of the two sides and the war score"],
	"map_modes": ["Map modes", "Political, terrain, resource... buttons"],
	"power_ranking": ["Power ranking", "Rank and score of the countries"],
	"country_selection": ["Country selection", "Screen for picking a country at the start"],
	# RPG
	"spell_bar": ["Spell bar", "Spells at the bottom center with mana costs and keys"],
	"boss_health": ["Boss health", "Health bar of a big enemy at the top"],
	"item_card": ["Item card", "Name, rarity and stats of the item"],
	"blacksmith": ["Blacksmith", "Making items from materials"],
	"chest": ["Chest", "Items found, take all"],
	"death_screen": ["Death screen", "Respawn, main menu"],
	"level_up": ["Level up", "Celebration and new points"],
	"party_panel": ["Party", "Health and mana of the companions"],
	"effects": ["Effects", "Healing / poison icons at the top with their time"],
	"skills": ["Skills", "Spending skill points"],
	"world_map": ["World map", "Map picture and markers"],
	"dialogue_choices": ["Dialogue choices", "Three answers in a conversation"],
	# Factory
	"build_menu": ["Build menu", "Raising buildings with money"],
	"technology_research": ["Research lab", "Technologies and their time"],
	"energy_panel": ["Energy", "Production, consumption, power plants"],
	"orders": ["Orders", "Customer requests, reward, deliver"],
	"transport_lines": ["Transport lines", "Routes, speed and status"],
	"workers": ["Workers", "Assigning workers to buildings"],
	"market_prices": ["Market prices", "Product prices and their change"],
	"production_chart": ["Production chart", "Made per minute"],
	"alerts": ["Alerts", "Stopped machines, full storages"],
	"machine_list": ["Machines", "Status of all machines"],
	"goals": ["Goals", "Level goals and their progress"],
	"environment_panel": ["Environment", "Pollution and people's happiness"],
}

## Layout data.
const SPECS := {
	"game_over": {"kind": "card", "shade": true, "title": "You lost", "icon": "alert", "rows": [["Score", "1,250"], ["Time", "12:34"], ["Best", "2,400"]], "buttons": [["Try again", "AccentButton"], ["Main menu", ""]]},
	"victory_screen": {"kind": "card", "shade": true, "title": "You won!", "stars": 3, "rows": [["Score", "3,100"], ["Time", "08:12"]], "buttons": [["Continue", "AccentButton"], ["Main menu", ""]]},
	"death_screen": {"kind": "card", "shade": true, "title": "You died", "icon": "heart", "text": "The Cave Dragon defeated you.", "buttons": [["Respawn", "AccentButton"], ["Main menu", ""]]},
	"level_up": {"kind": "card", "title": "Level 4!", "stars": 1, "text": "+3 skill points\n+10 max health", "buttons": [["OK", "AccentButton"]], "close": true},
	"name_entry": {"kind": "card", "title": "New game", "text": "What is your name?", "field": "Hero", "buttons": [["Start", "AccentButton"]]},
	"credits": {"kind": "card", "title": "Credits", "rows": [["Made by", "Your name"], ["Art", "—"], ["Music", "—"], ["Thanks", "For playing"]], "buttons": [["Close", ""]], "close": true},
	"controls": {"kind": "rows", "title": "Controls", "width": 340, "rows": [
		{"title": "Walk", "tag": "W A S D"}, {"title": "Jump / pause", "tag": "Spacer"}, {"title": "Menu", "tag": "Esc"},
		{"title": "Bag", "tag": "I"}, {"title": "Character", "tag": "C"}, {"title": "Quests", "tag": "J"}]},
	"high_scores": {"kind": "rows", "title": "High scores", "width": 320, "rows": [
		{"icon": "crown", "title": "1. Alice", "value": "4,820"}, {"icon": "star", "title": "2. Mark", "value": "4,100"},
		{"icon": "star", "title": "3. Zoe", "value": "3,950"}, {"title": "4. John", "value": "2,700"}, {"title": "5. Oliver", "value": "1,240"}]},
	"diplomacy_window": {"kind": "rows", "title": "Diplomacy", "width": 440, "rows": [
		{"icon": "flag", "color": "#3a6fd8", "title": "Venice", "sub": "Trade agreement", "bar": 80, "tag": "Friend"},
		{"icon": "flag", "color": "#d8b13a", "title": "Hungary", "sub": "Border dispute", "bar": 25, "tag": "War"},
		{"icon": "flag", "color": "#3ad86f", "title": "Mamluks", "sub": "", "bar": 55, "tag": "Peace"},
		{"icon": "flag", "color": "#9b3ad8", "title": "Safavids", "sub": "Tension", "bar": 35, "tag": "Peace"}],
		"buttons": [["Declare war", ""], ["Offer an alliance", "AccentButton"], ["Trade", ""]]},
	"army_panel": {"kind": "rows", "title": "1st Army", "width": 340, "top": "Commander: Hasan Pasha", "rows": [
		{"icon": "sword", "title": "Infantry", "value": "8,000"}, {"icon": "shield", "title": "Shield bearer", "value": "3,000"},
		{"icon": "crown", "title": "Cavalry", "value": "2,500"}, {"icon": "castle", "title": "Siege", "value": "12"},
		{"title": "Morale", "bar": 72, "variation": "ExperienceBar"}], "buttons": [["Attack", "AccentButton"], ["Retreat", ""]]},
	"research_list": {"kind": "rows", "title": "Research", "width": 400, "rows": [
		{"icon": "book", "title": "Printing press", "sub": "Left: 3 months", "bar": 70, "tag": "In progress"},
		{"icon": "castle", "title": "Star fort", "sub": "300 gold", "button": "Research"},
		{"icon": "ship", "title": "Galleon", "sub": "450 gold", "button": "Research"},
		{"icon": "scales", "title": "Banking", "sub": "First: Printing press", "tag": "Locked"}]},
	"trade_window": {"kind": "rows", "title": "Trade", "width": 420, "rows": [
		{"icon": "wheat", "title": "Wheat", "sub": "Price ▲ 4%", "value": "12", "buttons": ["Buy", "Sell"]},
		{"icon": "tree", "title": "Lumber", "sub": "Price ▼ 2%", "value": "8", "buttons": ["Buy", "Sell"]},
		{"icon": "iron", "title": "Iron", "sub": "Price ▲ 9%", "value": "30", "buttons": ["Buy", "Sell"]},
		{"icon": "book", "title": "Silk", "sub": "Price unchanged", "value": "55", "buttons": ["Buy", "Sell"]}]},
	"event_log": {"kind": "rows", "title": "Event log", "width": 380, "scroll": 220, "rows": [
		{"icon": "letter", "title": "Venice signed a trade agreement", "sub": "3 March 1453"},
		{"icon": "sword", "title": "Hungary declared war", "sub": "28 February 1453"},
		{"icon": "wheat", "title": "Rich harvest in Bursa", "sub": "12 February 1453"},
		{"icon": "book", "title": "Printing press research started", "sub": "1 February 1453"},
		{"icon": "crown", "title": "A new ruler took the throne", "sub": "1 January 1453"}]},
	"power_ranking": {"kind": "rows", "title": "Power ranking", "width": 320, "rows": [
		{"icon": "crown", "title": "1. Ottomans", "value": "1,240"}, {"color": "#3a6fd8", "title": "2. Venice", "value": "980"},
		{"color": "#d8b13a", "title": "3. Hungary", "value": "760"}, {"color": "#3ad86f", "title": "4. Mamluks", "value": "720"}, {"color": "#9b3ad8", "title": "5. Safavids", "value": "610"}]},
	"item_card": {"kind": "card", "title": "Fire Sword", "icon": "sword", "tag": "Rare", "text": "Found in the dragon's lair. Burns.", "rows": [["Attack", "+12"], ["Speed", "+3"], ["Fire damage", "+5"]], "buttons": [["Equip", "AccentButton"], ["Drop", ""]], "close": true},
	"blacksmith": {"kind": "rows", "title": "Blacksmith", "width": 400, "rows": [
		{"icon": "sword", "title": "Iron sword", "sub": "3 iron, 1 wood", "button": "Craft"},
		{"icon": "shield", "title": "Shield", "sub": "4 iron, 2 wood", "button": "Craft"},
		{"icon": "key", "title": "Lockpick", "sub": "1 iron", "button": "Craft"},
		{"icon": "hammer", "title": "Hammer", "sub": "2 iron, 2 wood", "button": "Craft", "tag": "Missing"}]},
	"skills": {"kind": "rows", "title": "Skills", "width": 360, "top": "Points to spend: 3", "hotkey": KEY_K, "rows": [
		{"icon": "sword", "title": "Sword mastery", "value": "3/5", "button": "+"}, {"icon": "shield", "title": "Defense", "value": "1/5", "button": "+"},
		{"icon": "lightning", "title": "Lightning", "value": "0/3", "button": "+"}, {"icon": "heart", "title": "Healing", "value": "2/3", "button": "+"},
		{"icon": "eye", "title": "Stealth", "value": "0/5", "button": "+"}]},
	"dialogue_choices": {"kind": "card", "title": "Old man", "icon": "people", "text": "Do not go into the forest, child. There are wolves.", "buttons": [["I can handle the wolves.", "AccentButton"], ["Is there another way?", ""], ["Goodbye.", ""]], "column": true, "bottom": true},
	"technology_research": {"kind": "rows", "title": "Research lab", "width": 420, "rows": [
		{"icon": "lightning", "title": "Electricity", "sub": "Done", "tag": "Ready"},
		{"icon": "gear", "title": "Automation", "sub": "4 min left", "bar": 60},
		{"icon": "flask", "title": "Chemistry", "sub": "200 science", "button": "Research"},
		{"icon": "plane", "title": "Flight", "sub": "First: Chemistry", "tag": "Locked"}]},
	"energy_panel": {"kind": "rows", "title": "Energy", "width": 360, "rows": [
		{"icon": "lightning", "title": "Production", "value": "120 MW", "bar": 100, "variation": "ExperienceBar"},
		{"icon": "factory", "title": "Consumption", "value": "95 MW", "bar": 79, "variation": "HealthBar"},
		{"icon": "oil", "title": "Oil power plant", "sub": "Fuel: 60", "tag": "Working"},
		{"icon": "globe", "title": "Wind turbine ×3", "sub": "Depends on the wind", "tag": "Working"}]},
	"orders": {"kind": "rows", "title": "Orders", "width": 440, "rows": [
		{"icon": "gear", "title": "40 Gears", "sub": "Reward: 800 money", "bar": 75, "button": "Deliver"},
		{"icon": "hammer", "title": "15 Tools", "sub": "Reward: 1,200 money", "bar": 20, "button": "Deliver"},
		{"icon": "tank", "title": "2 Tractors", "sub": "Reward: 5,000 money · 3 days", "bar": 0, "button": "Deliver"}]},
	"transport_lines": {"kind": "rows", "title": "Transport lines", "width": 420, "rows": [
		{"icon": "iron", "title": "Mine → Press", "sub": "Belt · 30/min", "tag": "Flowing"},
		{"icon": "gear", "title": "Press → Storage", "sub": "Belt · 15/min", "tag": "Flowing"},
		{"icon": "oil", "title": "Well → Refinery", "sub": "Pipe · 60/min", "tag": "Blocked"},
		{"icon": "tank", "title": "Storage → Harbor", "sub": "Truck ×2", "tag": "On the way"}], "buttons": [["New line", "AccentButton"]]},
	"workers": {"kind": "rows", "title": "Workers", "width": 380, "top": "Idle: 6 workers", "rows": [
		{"icon": "iron", "title": "Mine", "value": "12/20", "buttons": ["−", "+"]}, {"icon": "factory", "title": "Press", "value": "8/10", "buttons": ["−", "+"]},
		{"icon": "oil", "title": "Refinery", "value": "4/12", "buttons": ["−", "+"]}, {"icon": "book", "title": "Laboratory", "value": "3/6", "buttons": ["−", "+"]}]},
	"market_prices": {"kind": "rows", "title": "Market prices", "width": 340, "rows": [
		{"icon": "iron", "title": "Iron", "value": "12", "tag": "▲ %5"}, {"icon": "gear", "title": "Gears", "value": "45", "tag": "▼ %3"},
		{"icon": "oil", "title": "Oil", "value": "30", "tag": "▲ %12"}, {"icon": "hammer", "title": "Tool", "value": "80", "tag": "="},
		{"icon": "tank", "title": "Tractor", "value": "2,400", "tag": "▲ %1"}]},
	"production_chart": {"kind": "rows", "title": "Production (per minute)", "width": 380, "rows": [
		{"icon": "iron", "title": "Iron", "value": "60", "bar": 100}, {"icon": "gear", "title": "Gears", "value": "28", "bar": 47},
		{"icon": "hammer", "title": "Tool", "value": "9", "bar": 15}, {"icon": "oil", "title": "Oil", "value": "40", "bar": 67}]},
	"alerts": {"kind": "rows", "title": "Alerts", "width": 400, "rows": [
		{"icon": "alert", "title": "Press 2 stopped", "sub": "No iron arriving", "tag": "Urgent"},
		{"icon": "folder", "title": "Storage 95% full", "sub": "Build a new storage", "tag": "Warning"},
		{"icon": "lightning", "title": "Not enough energy", "sub": "Consumption exceeds production", "tag": "Warning"}], "buttons": [["Delete all", ""]]},
	"machine_list": {"kind": "rows", "title": "Machines", "width": 420, "rows": [
		{"icon": "factory", "title": "Press 1", "sub": "Iron → Gears", "bar": 65, "tag": "Working"},
		{"icon": "factory", "title": "Press 2", "sub": "Iron → Gears", "bar": 0, "tag": "Stopped"},
		{"icon": "hammer", "title": "Workshop", "sub": "Gears → Tools", "bar": 30, "tag": "Working"},
		{"icon": "oil", "title": "Refinery", "sub": "Crude oil → Fuel", "bar": 85, "tag": "Working"}]},
	"goals": {"kind": "rows", "title": "Goals", "width": 380, "rows": [
		{"icon": "gear", "title": "Make 100 gears", "sub": "64 / 100", "bar": 64},
		{"icon": "money", "title": "Save 10,000 money", "sub": "5.000 / 10.000", "bar": 50},
		{"icon": "lightning", "title": "Build a power plant", "sub": "Done", "tag": "✓"}]},
	"environment_panel": {"kind": "rows", "title": "Environment", "width": 340, "rows": [
		{"icon": "tree", "title": "Pollution", "bar": 40, "variation": "HealthBar", "value": "%40"},
		{"icon": "people", "title": "People's happiness", "bar": 70, "variation": "ExperienceBar", "value": "%70"},
		{"icon": "alert", "title": "If pollution passes 60%", "sub": "the people go on strike"}]},
	"build_menu": {"kind": "grid", "title": "Construction", "columns": 3, "value": "money", "unit": "money", "items": [["iron", "Mine", 500], ["factory", "Press", 800], ["hammer", "Workshop", 1200], ["folder", "Storage", 300], ["lightning", "Power plant", 2000], ["oil", "Well", 900]]},
	"recruitment": {"kind": "grid", "title": "Recruit", "columns": 4, "value": "gold", "unit": "gold", "items": [["sword", "Infantry", 50], ["shield", "Shield bearer", 60], ["crown", "Cavalry", 120], ["castle", "Cannon", 200]]},
	"chest": {"kind": "grid", "title": "Chest", "columns": 4, "loot": true, "items": [["sword", "Sword", 1], ["heart", "Potion", 3], ["key", "Key", 1], ["money", "Gold", 25], ["", "", 0], ["", "", 0], ["", "", 0], ["", "", 0]], "buttons": [["Take all", "AccentButton"]]},
}


static func has(key: String) -> bool:
	return PANELS.has(key)


static func make(key: String) -> Control:
	if SPECS.has(key):
		var spec: Dictionary = SPECS[key]
		match spec["kind"]:
			"rows":
				return _rows(key, spec)
			"card":
				return _card(key, spec)
			"grid":
				return _grid(key, spec)
	match key:
		"loading_screen":
			return _loading()
		"difficulty_selection":
			return _difficulty()
		"tutorial_tip":
			return _hint()
		"country_panel":
			return _country()
		"tax_settings":
			return _taxes()
		"war_status":
			return _war()
		"map_modes":
			return _map_modes()
		"country_selection":
			return _pick_country()
		"spell_bar":
			return _spells()
		"boss_health":
			return _boss()
		"party_panel":
			return _party()
		"effects":
			return _effects()
		"world_map":
			return _world_map()
	return null


static func _name(key: String) -> String:
	return P._ascii(PANELS[key][0]) if PANELS.has(key) else P._ascii(key)


# --- Layouts ------------------------------------------------------------------


## One row: icon, name / subtext, bar, value, tag, buttons.
static func row(info: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = P._ascii(info.get("title", "Row"))
	panel.theme_type_variation = "InnerPanel"
	var line := P._box(false, "Row")
	line.add_theme_constant_override("separation", 8)
	panel.add_child(line)
	if info.has("color"):
		line.add_child(flag(info["color"]))
	elif info.get("icon", ""):
		var picture := P._picture(info["icon"], 26, "Icon")
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(picture)
	var words := P._box(true, "Texts")
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(P._label(info.get("title", ""), "", "Name"))
	if info.get("sub", ""):
		words.add_child(P._label(info["sub"], "Muted", "Description"))
	line.add_child(words)
	if info.has("bar"):
		var bar := ProgressBar.new()
		bar.name = "Bar"
		bar.theme_type_variation = info.get("variation", "ExperienceBar")
		bar.value = info["bar"]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(90, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(bar)
	if info.get("value", ""):
		var value := P._label(info["value"], "", "Value")
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(value)
	if info.get("tag", ""):
		var tag := P._make("tag")
		tag.name = "Status"
		tag.get_node("Text").text = info["tag"]
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tag)
	var buttons: Array = info.get("buttons", [])
	if info.get("button", ""):
		buttons = [info["button"]]
	for text: String in buttons:
		var button := P._button(text, "", P._ascii(text) if P._ascii(text) != "Part" else ("Decrease" if text == "−" else "Increase"))
		button.custom_minimum_size.x = 34
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(button)
	return panel


static func _footer(parent: Control, buttons: Array, window: Control = null, close := false) -> void:
	if buttons.is_empty():
		return
	var line := P._box(false, "Buttons")
	line.alignment = BoxContainer.ALIGNMENT_END
	for info: Array in buttons:
		var button := P._button(info[0], info[1])
		button.custom_minimum_size.y = 36
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if close and window and button.name != "Close":
			button.pressed.connect(Callable(window, "close"), CONNECT_PERSIST)
		line.add_child(button)
	parent.add_child(line)


static func _rows(key: String, spec: Dictionary) -> Control:
	var made := P._window(spec["title"], spec.get("width", 360), _name(key))
	if spec.has("hotkey"):
		made[0].set("hotkey", spec["hotkey"])
	if spec.get("top", ""):
		made[1].add_child(P._label(spec["top"], "Accent", "Top"))
	var holder: Control = made[1]
	if spec.has("scroll"):
		var scroll := ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.custom_minimum_size.y = spec["scroll"]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		made[1].add_child(scroll)
		holder = P._box(true, "Rows")
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(holder)
	for info: Dictionary in spec["rows"]:
		holder.add_child(row(info))
	_footer(made[1], spec.get("buttons", []))
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]


static func _card(key: String, spec: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "Card"
	card.theme_type_variation = "WindowPanel"
	card.custom_minimum_size.x = 320 if not spec.get("column", false) else 520
	var column := P._box(true, "Layout")
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var top := P._box(false, "Top")
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	if spec.get("icon", ""):
		var picture := P._picture(spec["icon"], 56, "Icon")
		top.add_child(picture)
	var title := P._label(spec["title"], "Title", "Title")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	if spec.get("tag", ""):
		var tag := P._make("tag")
		tag.name = "Rarity"
		tag.get_node("Text").text = spec["tag"]
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tag)
	column.add_child(top)
	if spec.get("stars", 0):
		var stars := P._box(false, "Stars")
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in spec["stars"]:
			stars.add_child(P._picture("star", 48, "Star%d" % (i + 1)))
		column.add_child(stars)
	if spec.get("text", ""):
		var words := P._label(spec["text"], "", "Text")
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if not spec.get("column", false) else HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(words)
	if spec.get("field", ""):
		var field := LineEdit.new()
		field.name = "Entry"
		field.placeholder_text = spec["field"]
		column.add_child(field)
	if spec.has("rows"):
		var grid := GridContainer.new()
		grid.name = "Info"
		grid.columns = 2
		for pair: Array in spec["rows"]:
			var name_label := P._label(pair[0], "Muted", P._ascii(pair[0]) + "Name")
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(name_label)
			var value := P._label(pair[1], "", P._ascii(pair[0]))
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(value)
		column.add_child(grid)
	var root: Control = card
	if spec.get("shade", false):
		var dim := PanelContainer.new()
		var shade := StyleBoxFlat.new()
		shade.bg_color = Color(0, 0, 0, 0.6)
		dim.add_theme_stylebox_override("panel", shade)
		var center := CenterContainer.new()
		center.name = "Center"
		dim.add_child(center)
		center.add_child(card)
		root = dim
		P._place(dim, Control.PRESET_FULL_RECT)
	root.set_script(P.Window_)
	root.name = _name(key)
	root.set("draggable", false)
	if spec.get("shade", false):
		root.set("open_effect", 6)
	if spec.get("column", false):
		var choices := P._box(true, "Choices")
		for info: Array in spec["buttons"]:
			var choice := P._button(info[0], info[1], "")
			choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
			choice.custom_minimum_size.y = 34
			choice.pressed.connect(Callable(root, "close"), CONNECT_PERSIST)
			choices.add_child(choice)
		column.add_child(choices)
	else:
		_footer(column, spec.get("buttons", []), root, spec.get("close", false))
	if not spec.get("shade", false):
		P._place(card, Control.PRESET_CENTER_BOTTOM if spec.get("bottom", false) else Control.PRESET_CENTER, 12)
	return root


static func _grid(key: String, spec: Dictionary) -> Control:
	var made := P._window(spec["title"], 90.0 * spec.get("columns", 4) + 30, _name(key))
	if spec.has("value"):
		var counter := P._counter("money", 1000, P._ascii(spec["unit"]), spec["unit"].capitalize())
		counter.set("bound_to", spec["value"])
		made[1].add_child(counter)
	var grid := GridContainer.new()
	grid.name = "Boxes"
	grid.columns = spec.get("columns", 4)
	P._give(grid, "list")
	for item: Array in spec["items"]:
		if spec.get("loot", false):
			var slot := P._make("item_slot" if item[0] else "empty_slot") as Button
			slot.name = P._ascii(item[1]) if item[1] else "Box%d" % (grid.get_child_count() + 1)
			if item[0]:
				slot.set("picture", P.icon(item[0]))
				slot.set("count", item[2])
				slot.set("item_name", item[1])
				slot.get_node("Count").text = str(item[2])
				slot.get_node("Count").visible = item[2] > 1
			grid.add_child(slot)
			continue
		var tile := P._button("", "Slot", P._ascii(item[1]))
		tile.icon = P.icon(item[0])
		tile.expand_icon = true
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.custom_minimum_size = Vector2(80, 88)
		P._give(tile, "cost_button", {"title": item[1], "cost": item[2], "text_format": "{title}\n{cost} " + spec["unit"], "cost_value": spec["value"]})
		grid.add_child(tile)
	made[1].add_child(grid)
	_footer(made[1], spec.get("buttons", []))
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]


# --- Built by hand ------------------------------------------------------------


## Colored flag: a small plain piece of cloth with a thin edge.
static func flag(color: String, side := Vector2(26, 18), name := "Flag") -> Panel:
	var cloth := Panel.new()
	cloth.name = name
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color)
	style.border_color = Color(color).darkened(0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	cloth.add_theme_stylebox_override("panel", style)
	cloth.custom_minimum_size = side
	cloth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cloth


static func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


static func _shade(name: String) -> PanelContainer:
	var dim := PanelContainer.new()
	dim.name = name
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.05, 0.06, 0.08, 0.92)
	dim.add_theme_stylebox_override("panel", shade)
	P._place(dim, Control.PRESET_FULL_RECT)
	return dim


static func _loading() -> Control:
	var dim := _shade("LoadingScreen")
	var center := CenterContainer.new()
	center.name = "Center"
	dim.add_child(center)
	var column := P._box(true, "Layout")
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size.x = 460
	center.add_child(column)
	var title := P._label("Loading...", "Title", "Title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var bar := P._make("experience_bar")
	bar.name = "Progress"
	_drop(bar.get_node("Level"))
	bar.set("value", 65.0)
	bar.set("text_format", "{percent}%")
	bar.get_node("Bar/Text").text = "65%"
	column.add_child(bar)
	var tip := P._label("Tip: The space key pauses the game.", "Muted", "Tip")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tip)
	return dim


static func _difficulty() -> Control:
	var made := P._window("Difficulty", 360, "DifficultySelection")
	var group := ButtonGroup.new()
	for info: Array in [["Easy", "Enjoy the story.", "heart"], ["Center", "A balanced challenge.", "shield"], ["Hard", "Every mistake is costly.", "sword"]]:
		var choice := P._button("%s\n%s" % [info[0], info[1]], "", info[0])
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = info[0] == "Center"
		choice.icon = P.icon(info[2])
		choice.expand_icon = true
		choice.add_theme_constant_override("icon_max_width", 28)
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.custom_minimum_size.y = 52
		made[1].add_child(choice)
	_footer(made[1], [["Start", "AccentButton"]])
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]


static func _hint() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WindowPanel"
	panel.custom_minimum_size.x = 420
	panel.set_script(P.Window_)
	panel.name = "TutorialTip"
	panel.set("draggable", false)
	panel.set("open_effect", 2)
	var line := P._box(false, "Row")
	line.add_theme_constant_override("separation", 10)
	panel.add_child(line)
	line.add_child(P._picture("alert", 36, "Icon"))
	var words := P._box(true, "Texts")
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(P._label("Your first building", "Accent", "Title"))
	var text := P._label("Press the Buildings button and build a Market. A Market brings gold every day.", "", "Text")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(text)
	line.add_child(words)
	var ok := P._button("Got it", "AccentButton", "GotIt")
	ok.size_flags_vertical = Control.SIZE_SHRINK_END
	ok.pressed.connect(Callable(panel, "close"), CONNECT_PERSIST)
	line.add_child(ok)
	P._place(panel, Control.PRESET_CENTER_TOP, 56)
	return panel


static func _country() -> Control:
	var made := P._window("Ottomans", 380, "CountryPanel")
	var top := P._box(false, "Top")
	top.add_theme_constant_override("separation", 12)
	var holder := PanelContainer.new()
	holder.name = "FlagFrame"
	holder.theme_type_variation = "InnerPanel"
	holder.add_child(flag("#c0392b", Vector2(72, 50)))
	top.add_child(holder)
	var names := P._box(true, "Names")
	names.add_child(P._label("Sultan Mehmed", "Accent", "Ruler"))
	names.add_child(P._label("Ruler · 21 years old", "Muted", "RulerInfo"))
	names.add_child(P._label("Capital: Edirne", "", "Capital"))
	top.add_child(names)
	made[1].add_child(top)
	var grid := GridContainer.new()
	grid.name = "Info"
	grid.columns = 2
	for pair: Array in [["Population", "4,200,000"], ["Monthly income", "+42 gold"], ["Army", "38,000"], ["Prestige", "62"], ["Religion", "Islam"]]:
		var name_label := P._label(pair[0], "Muted", P._ascii(pair[0]) + "Name")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		var value := P._label(pair[1], "", P._ascii(pair[0]))
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value)
	made[1].add_child(grid)
	_footer(made[1], [["Diplomacy", ""], ["Army", ""], ["Economy", ""]])
	P._place(made[0], Control.PRESET_CENTER_LEFT, 12)
	return made[0]


static func _taxes() -> Control:
	var made := P._window("Taxes and budget", 380, "TaxSettings")
	for info: Array in [["Tax", 30.0], ["Soldiers' pay", 70.0], ["Palace", 40.0]]:
		var setting := P._make("setting_row")
		setting.name = P._ascii(info[0])
		setting.set("title", info[0])
		setting.set("unit", "%")
		setting.set("value", info[1])
		setting.get_node("Name").text = info[0]
		setting.get_node("Name").custom_minimum_size.x = 100
		setting.get_node("Slider").value = info[1]
		setting.get_node("Value").text = "%d%%" % int(info[1])
		made[1].add_child(setting)
	made[1].add_child(HSeparator.new())
	for info: Dictionary in [{"icon": "money", "title": "Income", "value": "+120"}, {"icon": "sword", "title": "Expenses", "value": "−80"}, {"icon": "scales", "title": "Balance", "value": "+40", "tag": "In surplus"}]:
		made[1].add_child(row(info))
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]


static func _war() -> Control:
	var made := P._window("War with Hungary", 440, "WarStatus")
	var sides := P._box(false, "Sides")
	sides.add_theme_constant_override("separation", 12)
	for side: Array in [["Ottomans", "#c0392b", 64.0, "HealthBar"], ["Hungary", "#d8b13a", 41.0, "ExperienceBar"]]:
		var column := P._box(true, P._ascii(side[0]))
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := P._box(false, "Top")
		head.add_child(flag(side[1], Vector2(28, 19)))
		head.add_child(P._label(side[0], "Accent", "Name"))
		column.add_child(head)
		column.add_child(P._label("Soldiers: %s" % ("38,000" if side[0] == "Ottomans" else "24,000"), "Muted", "Soldiers"))
		var bar := ProgressBar.new()
		bar.name = "Strength"
		bar.theme_type_variation = side[3]
		bar.value = side[2]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 16
		column.add_child(bar)
		sides.add_child(column)
	made[1].add_child(sides)
	made[1].add_child(P._label("War score: +23 (in our favor)", "", "Score"))
	_footer(made[1], [["Offer peace", "AccentButton"], ["Surrender", ""]])
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]


static func _map_modes() -> Control:
	var bar := PanelContainer.new()
	bar.name = "MapModes"
	bar.theme_type_variation = "WindowPanel"
	var line := P._box(false, "Modes")
	line.add_theme_constant_override("separation", 4)
	bar.add_child(line)
	var group := ButtonGroup.new()
	for info: Array in [["flag", "Political"], ["tree", "Terrain"], ["iron", "Resource"], ["people", "Population"], ["scales", "Trade"]]:
		var button := P._button("", "", P._ascii(info[1]))
		button.icon = P.icon(info[0])
		button.expand_icon = true
		button.custom_minimum_size = Vector2(40, 40)
		button.tooltip_text = info[1]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = info[1] == "Political"
		line.add_child(button)
	P._place(bar, Control.PRESET_BOTTOM_LEFT, 12)
	return bar


static func _pick_country() -> Control:
	var made := P._window("Choose your country", 520, "CountrySelection")
	var grid := GridContainer.new()
	grid.name = "Countries"
	grid.columns = 3
	var group := ButtonGroup.new()
	for info: Array in [["Ottomans", "#c0392b"], ["Venice", "#3a6fd8"], ["Hungary", "#d8b13a"], ["Mamluks", "#3ad86f"], ["Safavids", "#9b3ad8"], ["Byzantium", "#8e44ad"]]:
		var button := P._button("", "Slot", P._ascii(info[0]))
		button.custom_minimum_size = Vector2(150, 84)
		var title := P._label(info[0], "", "Name")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 6)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(title)
		var cloth := flag(info[1], Vector2(54, 36))
		cloth.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 10)
		cloth.grow_horizontal = Control.GROW_DIRECTION_BOTH
		button.add_child(cloth)
		button.add_theme_constant_override("h_separation", 0)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = info[0] == "Ottomans"
		grid.add_child(button)
	made[1].add_child(grid)
	var about := P._label("Ottomans: strong army, rich lands. Difficulty: Easy", "Muted", "Description")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made[1].add_child(about)
	_footer(made[1], [["Start", "AccentButton"]])
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]


static func _spells() -> Control:
	var bar := PanelContainer.new()
	bar.name = "SpellBar"
	bar.theme_type_variation = "WindowPanel"
	var line := P._box(false, "Spells")
	line.add_theme_constant_override("separation", 4)
	bar.add_child(line)
	for info: Array in [["lightning", "Lightning", 20, KEY_Q], ["heart", "Healing", 30, KEY_E], ["shield", "Shield", 15, KEY_R], ["star", "Meteor shower", 60, KEY_F], ["eye", "Invisibility", 40, KEY_G]]:
		var button := P._button("", "Slot", P._ascii(info[1]))
		button.icon = P.icon(info[0])
		button.expand_icon = true
		button.custom_minimum_size = Vector2(56, 56)
		button.tooltip_text = "%s · %d mana (%s)" % [info[1], info[2], OS.get_keycode_string(info[3])]
		button.shortcut = Shortcut.new()
		var press := InputEventKey.new()
		press.keycode = info[3]
		button.shortcut.events = [press]
		var key_label := P._label(OS.get_keycode_string(info[3]), "", "Key")
		key_label.add_theme_font_size_override("font_size", 12)
		key_label.add_theme_constant_override("outline_size", 4)
		key_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		key_label.position = Vector2(4, 1)
		button.add_child(key_label)
		var cost := P._label(str(info[2]), "", "Mana")
		cost.add_theme_font_size_override("font_size", 12)
		cost.add_theme_constant_override("outline_size", 4)
		cost.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		cost.add_theme_color_override("font_color", Color("#7fb8ff"))
		cost.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 3)
		cost.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		cost.grow_vertical = Control.GROW_DIRECTION_BEGIN
		button.add_child(cost)
		line.add_child(button)
	P._place(bar, Control.PRESET_CENTER_BOTTOM, 84)
	return bar


static func _boss() -> Control:
	var panel := PanelContainer.new()
	panel.name = "BossHealth"
	panel.theme_type_variation = "WindowPanel"
	panel.custom_minimum_size.x = 520
	var column := P._box(true, "Layout")
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	var title := P._label("Cave Dragon", "Title", "Name")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var health := P._make("health_bar")
	_drop(health.get_node("Icon"))
	health.set("max_value", 5000.0)
	health.set("value", 3500.0)
	health.get_node("Bar").max_value = 5000
	health.get_node("Bar").value = 3500
	health.get_node("Bar").custom_minimum_size.y = 26
	health.get_node("Bar/Text").text = "3500 / 5000"
	column.add_child(health)
	P._place(panel, Control.PRESET_CENTER_TOP, 12)
	return panel


static func _party() -> Control:
	var panel := PanelContainer.new()
	panel.name = "Party"
	panel.theme_type_variation = "WindowPanel"
	panel.custom_minimum_size.x = 230
	var column := P._box(true, "Members")
	panel.add_child(column)
	for info: Array in [["Alan", 90.0, 60.0], ["Ella", 45.0, 80.0], ["Boris", 100.0, 20.0]]:
		var line := P._box(false, P._ascii(info[0]))
		var face := PanelContainer.new()
		face.name = "Face"
		face.theme_type_variation = "InnerPanel"
		face.add_child(P._picture("people", 32, "Picture"))
		line.add_child(face)
		var bars := P._box(true, "Bars")
		bars.add_theme_constant_override("separation", 2)
		bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bars.add_child(P._label(info[0], "Accent", "Name"))
		for pair: Array in [["Health", info[1], "HealthBar"], ["Mana", info[2], "ExperienceBar"]]:
			var bar := ProgressBar.new()
			bar.name = pair[0]
			bar.theme_type_variation = pair[2]
			bar.value = pair[1]
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(120, 8)
			bars.add_child(bar)
		line.add_child(bars)
		column.add_child(line)
	P._place(panel, Control.PRESET_CENTER_LEFT, 12)
	return panel


static func _effects() -> Control:
	var line := P._box(false, "Effects")
	line.add_theme_constant_override("separation", 4)
	for info: Array in [["heart", "Healing", "12 s"], ["shield", "Protection", "30 s"], ["lightning", "Speed", "5 s"], ["alert", "Poison", "8 s"]]:
		var box := P._box(true, P._ascii(info[1]))
		box.add_theme_constant_override("separation", 0)
		box.tooltip_text = info[1]
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		var frame := PanelContainer.new()
		frame.name = "Frame"
		frame.theme_type_variation = "InnerPanel"
		frame.add_child(P._picture(info[0], 28, "Icon"))
		box.add_child(frame)
		var time := P._label(info[2], "Muted", "Duration")
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		time.add_theme_font_size_override("font_size", 12)
		box.add_child(time)
		line.add_child(box)
	P._place(line, Control.PRESET_TOP_RIGHT, 12)
	return line


static func _world_map() -> Control:
	var made := P._window("World map", 560, "WorldMap")
	made[0].set("hotkey", KEY_M)
	var line := P._box(false, "Row")
	made[1].add_child(line)
	var frame := PanelContainer.new()
	frame.name = "Map"
	frame.theme_type_variation = "InnerPanel"
	frame.custom_minimum_size = Vector2(360, 240)
	var picture := P._picture("map", 120, "Picture")
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.tooltip_text = "Put your own map picture here (Icons tab)"
	frame.add_child(picture)
	line.add_child(frame)
	var legend := P._box(true, "Markers")
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.add_child(P._label("Markers", "Accent", "Title"))
	for info: Dictionary in [{"icon": "house", "title": "Village"}, {"icon": "castle", "title": "Castle"}, {"icon": "alert", "title": "Quest"}, {"icon": "star", "title": "You"}]:
		legend.add_child(row(info))
	line.add_child(legend)
	P._place(made[0], Control.PRESET_CENTER)
	return made[0]
