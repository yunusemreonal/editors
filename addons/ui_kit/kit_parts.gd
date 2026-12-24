@tool
## The parts in the side panel. Each one is built from real Godot nodes and saved as a scene in the parts/ folder.
extends RefCounted

const FOLDER := "res://addons/ui_kit/parts/"
const ICONS := "res://addons/ui_kit/icons/%s.svg"
const Window_ = preload("window.gd")
## Small scripts that make the parts work.
const SCRIPTS := "res://addons/ui_kit/scripts/"

## key: [name, description, editor icon]
const BASIC := {
	"text": ["Text", "Plain text (Label)", "Label"],
	"title": ["Title", "Large text (Label, Title type)", "Label"],
	"button": ["Button", "A button to press (Button). Select it and press Write code to open its script.", "Button"],
	"icon_button": ["Icon button", "Square button with only an icon", "Button"],
	"picture": ["Picture", "Picture or icon (TextureRect)", "TextureRect"],
	"bar": ["Bar", "A bar that fills up: health, loading... (ProgressBar)", "ProgressBar"],
	"slider": ["Slider", "For settings such as sound (HSlider)", "HSlider"],
	"checkbox": ["Checkbox", "On / off (CheckBox)", "CheckBox"],
	"dropdown": ["Drop-down", "Drop-down list (OptionButton)", "OptionButton"],
	"text_field": ["Text field", "A box the player types in (LineEdit)", "LineEdit"],
	"panel": ["Panel", "A box with a painted background. Put parts inside.", "PanelContainer"],
	"inner_panel": ["Inner panel", "Dark box inside a panel", "PanelContainer"],
	"column": ["Column", "Arranges its contents from top to bottom (VBoxContainer)", "VBoxContainer"],
	"row": ["Row", "Arranges its contents side by side (HBoxContainer)", "HBoxContainer"],
	"grid": ["Grid", "Arranges in rows (GridContainer)", "GridContainer"],
	"tabs": ["Tabs", "Page with tabs (TabContainer)", "TabContainer"],
	"scroll_area": ["Scroll area", "Scrolls what does not fit (ScrollContainer)", "ScrollContainer"],
	"spacer": ["Spacer", "Leaves a gap and pushes the others away", "Control"],
}
## Ready-made parts: the small decorated pieces that make up the built-in panels. key: [name, description]
const MIDDLE := {
	"item_slot": ["Item slot", "Item slot with an icon, count at the bottom right"],
	"empty_slot": ["Empty slot", "Empty item slot"],
	"building_box": ["Building box", "Box with an icon, name and cost"],
	"resource_counter": ["Resource counter", "Icon, number and increase: gold, population..."],
	"health_bar": ["Health bar", "Red bar with a heart icon and a number inside"],
	"experience_bar": ["Experience bar", "Level and a yellow bar that fills up"],
	"cost_button": ["Cost button", "Buy button with a coin icon"],
	"accent_button": ["Large button", "Main button that stands out: Start, Confirm..."],
	"icon_text_button": ["Icon + text", "Button with an icon on the left and text next to it"],
	"close_button": ["Close button", "The × in the corner"],
	"title_bar": ["Title bar", "Window title and ×"],
	"section_title": ["Section title", "Small colored title with a line under it"],
	"info_row": ["Info row", "Name on the left, value on the right: Population 12,000"],
	"setting_row": ["Setting row", "Name, slider and value"],
	"tab_buttons": ["Tab buttons", "Buttons where selecting one releases the others"],
	"portrait": ["Portrait", "Framed face picture and name"],
	"search_box": ["Search box", "Text field with a magnifier"],
	"time_buttons": ["Time buttons", "Date, pause and speed buttons"],
	"tag": ["Tag", "Small colored badge: New, x2..."],
	"value_text": ["Value text", "Shows a value from the store: Gold: {gold}"],
	"box_list": ["Box list", "Boxes multiplied from a list: fill([...])"],
}
const READY := {
	"strategy_screen": ["Strategy screen", "Full screen: top bar, time, info box, minimap spot, menu buttons and building window"],
	"rpg_screen": ["RPG screen", "Full screen: portrait, health and experience, quick slots, bag (I key)"],
	"window": ["Window", "Window with a title that can be closed and dragged"],
	"top_bar": ["Top bar", "Gold, population, soldiers and date"],
	"main_menu": ["Main menu", "Game name and four buttons"],
	"confirm_window": ["Yes / No", "Are you sure? question"],
	"info_box": ["Info box", "Info on a province or unit at the bottom left"],
	"building_window": ["Building window", "Building buttons with icons"],
	"inventory": ["Bag", "Item slots"],
	"settings": ["Settings", "Sound, fullscreen, language"],
	"speech": ["Speech box", "Face picture, text and a Continue button"],
	"notice": ["Notice", "Short message at the bottom right"],
	"pause_menu": ["Pause menu", "Opens with Esc: resume, save, settings, main menu"],
	"save_screen": ["Save screen", "Three save slots: saving and loading work by themselves"],
	"event_window": ["Event window", "Event with a picture and choices: drought, revolt..."],
	"character_window": ["Character window", "Portrait, stats and equipped items (C key)"],
	"quest_list": ["Quest list", "Quests to do (J key)"],
	"merchant": ["Merchant", "Buying items with gold"],
	"factory_screen": ["Factory screen", "Full screen: resource bar, machine panel, production and storage windows"],
	"production_window": ["Production window", "Recipes: inputs → product, progress bar"],
	"storage_window": ["Storage window", "Count of every resource"],
	"machine_panel": ["Machine panel", "Status, energy and production of the machine"],
}

## Templates: panels by game type and the values that go to the Values tab [title, start].
const TEMPLATES := {
	"general": {"name": "General", "icon": "folder", "about": "Menus and windows useful in every game.", "panels": ["main_menu", "pause_menu", "save_screen", "settings", "confirm_window", "loading_screen", "game_over", "victory_screen", "name_entry", "difficulty_selection", "controls", "high_scores", "tutorial_tip", "credits", "window", "notice"], "values": []},
	"strategy": {"name": "Strategy", "icon": "flag", "about": "Map games: countries, armies, diplomacy, economy.", "panels": ["strategy_screen", "top_bar", "country_panel", "info_box", "building_window", "event_window", "diplomacy_window", "army_panel", "recruitment", "war_status", "research_list", "tax_settings", "trade_window", "event_log", "power_ranking", "map_modes", "country_selection"], "values": [["Gold", 250], ["Population", 47000], ["Soldiers", 12000], ["Prestige", 35]]},
	"rpg": {"name": "RPG", "icon": "sword", "about": "Hero games: health, spells, bag, quests, merchant.", "panels": ["rpg_screen", "inventory", "character_window", "quest_list", "merchant", "speech", "dialogue_choices", "spell_bar", "boss_health", "party_panel", "effects", "item_card", "chest", "blacksmith", "skills", "world_map", "level_up", "death_screen"], "values": [["Health", 90], ["Mana", 40], ["Gold", 120], ["Experience", 45]]},
	"factory": {"name": "Factory", "icon": "factory", "about": "Production games: machines, recipes, storage, energy, orders.", "panels": ["factory_screen", "production_window", "storage_window", "machine_panel", "build_menu", "machine_list", "energy_panel", "orders", "transport_lines", "workers", "technology_research", "market_prices", "production_chart", "alerts", "goals", "environment_panel"], "values": [["Money", 5000], ["Iron", 120], ["Gears", 30], ["Oil", 60], ["Energy", 80]]},
}


## Panels that belong to template folders (kit_templates.gd). Loaded when needed to avoid a cycle.
static func extra() -> GDScript:
	return load("res://addons/ui_kit/kit_templates.gd")


## All built-in panels: READY and the template panels.
static func all_ready() -> Dictionary:
	var all := READY.duplicate()
	all.merge(extra().PANELS)
	return all


## Parts and panels saved by the user.
const MINE := "res://ui/my_parts/"
const MINE_KINDS := {"part": "Part", "panel": "Panel"}


static func file_of(key: String) -> String:
	return key if key.begins_with("res://") else FOLDER + key + ".tscn"


## Parts you saved yourself: "part" or "panel".
## folder: subfolder name (for panels, a template folder or one you made); "" for the top level.
static func mine(kind: String, folder := "") -> PackedStringArray:
	var found := PackedStringArray()
	var folder_path := MINE + kind + "/" + (folder + "/" if folder else "")
	if not DirAccess.dir_exists_absolute(folder_path):
		return found
	for file in DirAccess.get_files_at(folder_path):
		if file.ends_with(".tscn"):
			found.append(folder_path + file)
	found.sort()
	return found


## All of your own files, subfolders included.
static func mine_all(kind: String) -> PackedStringArray:
	var found := mine(kind)
	for folder in mine_folders(kind):
		found.append_array(mine(kind, folder))
	return found


## Folders you made and template folders you saved panels into.
static func mine_folders(kind := "panel") -> PackedStringArray:
	var root := MINE + kind + "/"
	if not DirAccess.dir_exists_absolute(root):
		return PackedStringArray()
	var found := DirAccess.get_directories_at(root)
	found.sort()
	return found


static func is_mine(key: String) -> bool:
	return key.begins_with(MINE)


static func is_panel(key: String) -> bool:
	return READY.has(key) or extra().PANELS.has(key) or key.begins_with(MINE + "panel/")


static func title_of(key: String) -> String:
	if is_mine(key):
		return key.get_file().get_basename()
	return (BASIC.get(key, MIDDLE.get(key, READY.get(key, extra().PANELS.get(key, [key])))))[0]


## Saves the selected node as your own part or panel. Returns the saved file; "" if it failed.
static func save_mine(node: Node, kind: String, title: String, folder := "") -> String:
	var clean := title.strip_edges().validate_filename()
	if clean.is_empty() or not MINE_KINDS.has(kind):
		return ""
	var where := MINE + kind + "/" + (folder.validate_filename() + "/" if folder else "")
	var file := where + clean + ".tscn"
	var copy := node.duplicate()
	if copy is Control and kind == "part":
		copy.position = Vector2.ZERO
	var inside: Array[Node] = [copy]
	inside.append_array(descendants(copy))
	for child in inside:
		if child != copy:
			child.owner = copy
		# Connections to the scene's script (made with Write code) do not go with the part.
		for sig in child.get_signal_list():
			for link in child.get_signal_connection_list(sig.name):
				var target: Object = link.callable.get_object()
				if target is Node and target != copy and not copy.is_ancestor_of(target):
					child.disconnect(sig.name, link.callable)
	var scene := PackedScene.new()
	var error := scene.pack(copy)
	copy.free()
	if error != OK:
		return ""
	DirAccess.make_dir_recursive_absolute(where)
	if ResourceSaver.save(scene, file) != OK:
		return ""
	return file


static func icon(name: String) -> Texture2D:
	return load(ICONS % name)


# --- Helpers ------------------------------------------------------------------


static func _label(text: String, variation := "", name := "") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.name = name if name else _ascii(text)
	return label


static func _button(text: String, variation := "", name := "") -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.name = name if name else _ascii(text)
	return button


## Puts the built-in script on the node and sets its Inspector settings.
static func _give(node: Node, script: String, settings := {}) -> Node:
	node.set_script(load(SCRIPTS + script + ".gd"))
	for key: String in settings:
		node.set(key, settings[key])
	return node


## Icon, number and increase: Resource counter.
static func _counter(picture: String, amount: int, name: String, title: String, rise := 0) -> HBoxContainer:
	var pair := _box(false, name)
	pair.add_theme_constant_override("separation", 6)
	pair.mouse_filter = Control.MOUSE_FILTER_PASS
	pair.add_child(_picture(picture, 24, "Icon"))
	pair.add_child(_label(str(amount), "", "Number"))
	pair.add_child(_label("", "Muted", "Increase"))
	_give(pair, "resource_counter", {"value": amount, "increase": rise, "title": title, "bound_to": _ascii(title).to_snake_case()})
	return pair


static func _box(vertical := true, name := "") -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.name = name if name else ("Column" if vertical else "Row")
	return box


static func _picture(file: String, side: float, name := "Picture") -> TextureRect:
	var rect := TextureRect.new()
	rect.name = name
	rect.texture = icon(file)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * side
	return rect


static func _gap() -> Control:
	var gap := Control.new()
	gap.name = "Spacer"
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return gap


## Node names have no accents or spaces, so they are easy to write in code as $Name.
## Value name from the shown name: "Gold" → "gold".
static func key_of(title: String) -> String:
	return _ascii(title).to_snake_case()


static func _ascii(text: String) -> String:
	var plain := ""
	var upper := true
	for letter in text:
		letter = {"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "Ç": "C", "Ğ": "G", "İ": "I", "Ö": "O", "Ş": "S", "Ü": "U"}.get(letter, letter)
		if (letter >= "a" and letter <= "z") or (letter >= "A" and letter <= "Z") or (letter >= "0" and letter <= "9"):
			plain += letter.to_upper() if upper else letter
			upper = false
		else:
			upper = true
	return plain if plain else "Part"


## A window with a title bar, a close button and a content box.
static func _window(title: String, width: float, name := "Window") -> Array:
	var window := PanelContainer.new()
	window.name = name
	window.theme_type_variation = "WindowPanel"
	window.set_script(Window_)
	window.custom_minimum_size.x = width
	var column := _box(true, "Layout")
	window.add_child(column)
	var strip := PanelContainer.new()
	strip.name = "TitleBar"
	strip.theme_type_variation = "TitleBar"
	column.add_child(strip)
	var line := _box(false, "Row")
	strip.add_child(line)
	var label := _label(title, "Title", "Title")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	var close := _button("×", "FlatButton", "Close")
	close.tooltip_text = "Close"
	line.add_child(close)
	var inside := _box(true, "Content")
	inside.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(inside)
	return [window, inside]


## Layout. Grows inwards from the edge it leans on so that it does not leave the screen as the part grows.
static func _place(node: Control, preset: Control.LayoutPreset, margin := 0.0) -> void:
	node.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, int(margin))
	node.grow_horizontal = Control.GROW_DIRECTION_BOTH if node.anchor_left == 0.5 else (Control.GROW_DIRECTION_BEGIN if node.anchor_left == 1.0 else Control.GROW_DIRECTION_END)
	node.grow_vertical = Control.GROW_DIRECTION_BOTH if node.anchor_top == 0.5 else (Control.GROW_DIRECTION_BEGIN if node.anchor_top == 1.0 else Control.GROW_DIRECTION_END)


# --- Parts --------------------------------------------------------------------


static func build(key: String) -> Control:
	var node := _make(key)
	if BASIC.has(key):
		node.name = _ascii(BASIC[key][0])
	return node


static func _make(key: String) -> Control:
	match key:
		"text":
			return _label("Text")
		"title":
			return _label("Title", "Title")
		"button":
			var button := _button("Button")
			button.custom_minimum_size = Vector2(120, 36)
			return button
		"icon_button":
			var button := _button("")
			button.icon = icon("sword")
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.custom_minimum_size = Vector2(44, 44)
			return button
		"picture":
			return _picture("castle", 64)
		"bar":
			var bar := ProgressBar.new()
			bar.value = 60
			bar.custom_minimum_size = Vector2(160, 20)
			return bar
		"slider":
			var slider := HSlider.new()
			slider.value = 50
			slider.custom_minimum_size = Vector2(160, 20)
			return slider
		"checkbox":
			var check := CheckBox.new()
			check.text = "Option"
			return check
		"dropdown":
			var choice := OptionButton.new()
			for item: String in ["First", "Second", "Third"]:
				choice.add_item(item)
			choice.selected = 0
			choice.custom_minimum_size.x = 140
			return choice
		"text_field":
			var field := LineEdit.new()
			field.placeholder_text = "Type here"
			field.custom_minimum_size.x = 180
			return field
		"panel", "inner_panel":
			var panel := PanelContainer.new()
			panel.custom_minimum_size = Vector2(240, 140) if key == "panel" else Vector2(200, 80)
			panel.theme_type_variation = "" if key == "panel" else "InnerPanel"
			panel.add_child(_box(true, "Content"))
			return panel
		"column":
			return _box(true)
		"row":
			return _box(false)
		"grid":
			var grid := GridContainer.new()
			grid.columns = 3
			return grid
		"tabs":
			var tabs := TabContainer.new()
			tabs.custom_minimum_size = Vector2(280, 160)
			for title: String in ["First", "Second"]:
				var page := _box(true, _ascii(title))
				page.add_child(_label(title + " page"))
				tabs.add_child(page)
				tabs.set_tab_title(page.get_index(), title)
			return tabs
		"scroll_area":
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(240, 160)
			var inside := _box(true, "Content")
			inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(inside)
			return scroll
		"spacer":
			return _gap()
		"item_slot", "empty_slot":
			var slot := _button("", "Slot", "Box")
			slot.custom_minimum_size = Vector2(64, 64)
			slot.expand_icon = true
			slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if key == "item_slot":
				var count := _label("3", "", "Count")
				count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
				count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				count.grow_vertical = Control.GROW_DIRECTION_BEGIN
				count.add_theme_font_size_override("font_size", 13)
				count.add_theme_constant_override("outline_size", 4)
				count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
				count.add_theme_color_override("font_color", Color.WHITE)
				slot.add_child(count)
				_give(slot, "item_slot", {"picture": icon("sword"), "count": 3, "item_name": "Sword"})
			else:
				_give(slot, "item_slot", {"count": 0})
			return slot
		"building_box":
			var slot := _button("Market\n100 gold", "Slot", "Market")
			slot.icon = icon("market")
			slot.expand_icon = true
			slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			slot.custom_minimum_size = Vector2(84, 92)
			_give(slot, "cost_button", {"title": "Market", "cost": 100, "text_format": "{title}\n{cost} gold", "cost_value": "gold"})
			return slot
		"resource_counter":
			return _counter("money", 250, "Gold", "Gold", 25)
		"health_bar", "experience_bar":
			var health := key == "health_bar"
			var line := _box(false, "Health" if health else "Experience")
			line.add_theme_constant_override("separation", 6)
			line.custom_minimum_size.x = 240
			if health:
				line.add_child(_picture("heart", 24, "Icon"))
			else:
				line.add_child(_label("Level 3", "Accent", "Level"))
			var bar := ProgressBar.new()
			bar.name = "Bar"
			bar.theme_type_variation = "HealthBar" if health else "ExperienceBar"
			bar.value = 80 if health else 45
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(160, 22)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var number := _label("80 / 100" if health else "45 / 100", "", "Text")
			number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			number.add_theme_font_size_override("font_size", 13)
			number.add_theme_constant_override("outline_size", 4)
			number.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
			number.add_theme_color_override("font_color", Color.WHITE)
			bar.add_child(number)
			line.add_child(bar)
			return _give(line, "bar", {"value": 80.0 if health else 45.0, "text_format": "{value} / {max}"})
		"cost_button":
			var button := _button("Buy  100", "", "Buy")
			button.icon = icon("money")
			button.expand_icon = true
			button.custom_minimum_size = Vector2(150, 40)
			button.add_theme_constant_override("icon_max_width", 22)
			return _give(button, "cost_button", {"title": "Buy", "cost": 100, "cost_value": "gold"})
		"accent_button":
			var button := _button("Start", "AccentButton", "Start")
			button.custom_minimum_size = Vector2(180, 46)
			return button
		"icon_text_button":
			var button := _button("Buildings", "", "Buildings")
			button.icon = icon("house")
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 22)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.custom_minimum_size = Vector2(150, 40)
			return button
		"close_button":
			var close := _button("×", "FlatButton", "Close")
			close.tooltip_text = "Close"
			return _give(close, "close_button")
		"title_bar":
			var strip := PanelContainer.new()
			strip.name = "TitleBar"
			strip.theme_type_variation = "TitleBar"
			strip.custom_minimum_size.x = 280
			var line := _box(false, "Row")
			strip.add_child(line)
			var label := _label("Title", "Title", "Title")
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(label)
			line.add_child(_button("×", "FlatButton", "Close"))
			return strip
		"section_title":
			var column := _box(true, "Section")
			column.add_theme_constant_override("separation", 2)
			column.custom_minimum_size.x = 240
			column.add_child(_label("Economy", "Accent", "Title"))
			column.add_child(HSeparator.new())
			return column
		"info_row":
			var line := _box(false, "Population")
			line.custom_minimum_size.x = 240
			var title := _label("Population", "Muted", "Name")
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(title)
			line.add_child(_label("12,000", "", "Value"))
			return line
		"setting_row":
			var line := _box(false, "Sound")
			line.custom_minimum_size.x = 280
			var title := _label("Sound", "", "Name")
			title.custom_minimum_size.x = 60
			line.add_child(title)
			var slider := HSlider.new()
			slider.name = "Slider"
			slider.value = 70
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(slider)
			line.add_child(_label("70", "Muted", "Value"))
			return _give(line, "setting_row", {"title": "Sound", "value": 70.0})
		"tab_buttons":
			var line := _box(false, "Tabs")
			line.add_theme_constant_override("separation", 2)
			var group := ButtonGroup.new()
			for title: String in ["Army", "Economy", "Diplomacy"]:
				var button := _button(title)
				button.toggle_mode = true
				button.button_group = group
				button.button_pressed = title == "Army"
				button.custom_minimum_size.x = 96
				line.add_child(button)
			return _give(line, "tabs")
		"portrait":
			var column := _box(true, "Portrait")
			column.add_theme_constant_override("separation", 4)
			var frame := PanelContainer.new()
			frame.name = "Frame"
			frame.theme_type_variation = "InnerPanel"
			frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			frame.add_child(_picture("people", 80, "Picture"))
			column.add_child(frame)
			var title := _label("King Ahmet", "", "Name")
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(title)
			return column
		"search_box":
			var line := _box(false, "Search")
			line.add_theme_constant_override("separation", 4)
			line.custom_minimum_size.x = 240
			var field := LineEdit.new()
			field.name = "Text"
			field.placeholder_text = "Search..."
			field.clear_button_enabled = true
			field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(field)
			var find := _button("", "", "SearchField")
			find.icon = icon("magnifier")
			find.expand_icon = true
			find.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			find.custom_minimum_size = Vector2(36, 32)
			find.tooltip_text = "SearchField"
			line.add_child(find)
			return line
		"time_buttons":
			var line := _box(false, "Time")
			line.add_theme_constant_override("separation", 4)
			var date := _label("1 January 1200", "", "Date")
			date.custom_minimum_size.x = 110
			line.add_child(date)
			var stop := _button("", "", "Pause")
			stop.icon = icon("pause")
			stop.expand_icon = true
			stop.custom_minimum_size = Vector2(34, 30)
			stop.tooltip_text = "Pause"
			line.add_child(stop)
			for speed in 3:
				var fast := _button("›".repeat(speed + 1), "", "Speed%d" % (speed + 1))
				fast.custom_minimum_size = Vector2(34, 30)
				fast.tooltip_text = "Speed %d" % (speed + 1)
				line.add_child(fast)
			return _give(line, "clock")
		"tag":
			var tag := PanelContainer.new()
			tag.name = "Tag"
			tag.theme_type_variation = "Tag"
			tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			tag.add_child(_label("New", "TagText", "Text"))
			return tag
		"value_text":
			var label := _label("Gold: {gold}", "", "ValueText")
			return _give(label, "bound_text", {"template": "Gold: {gold}"})
		"box_list":
			var grid := GridContainer.new()
			grid.name = "BoxList"
			grid.columns = 4
			grid.add_child(_make("item_slot"))
			return _give(grid, "list")
		"strategy_screen":
			var screen := Control.new()
			screen.name = "StrategyScreen"
			screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_place(screen, Control.PRESET_FULL_RECT)
			screen.add_child(_make("top_bar"))
			var info := _make("info_box")
			screen.add_child(info)
			var mini := PanelContainer.new()
			mini.name = "MiniMap"
			mini.theme_type_variation = "WindowPanel"
			mini.custom_minimum_size = Vector2(230, 150)
			var mini_label := _label("Minimap goes here", "Muted", "Text")
			mini_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mini_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mini.add_child(mini_label)
			_place(mini, Control.PRESET_BOTTOM_RIGHT, 12)
			screen.add_child(mini)
			var shop := _make("building_window")
			shop.visible = false
			var menu := _box(false, "Menu")
			menu.add_theme_constant_override("separation", 6)
			for info_row: Array in [["Buildings", "house", "B"], ["Army", "sword", ""], ["Technology", "atom", ""], ["Diplomacy", "scales", ""]]:
				var button := _button(info_row[0], "", info_row[0])
				button.icon = icon(info_row[1])
				button.expand_icon = true
				button.add_theme_constant_override("icon_max_width", 20)
				button.custom_minimum_size = Vector2(118, 38)
				menu.add_child(button)
				if info_row[0] == "Buildings":
					button.tooltip_text = "Buildings (B)"
					button.pressed.connect(Callable(shop, "toggle"), CONNECT_PERSIST)
			_place(menu, Control.PRESET_CENTER_BOTTOM, 12)
			screen.add_child(menu)
			shop.set("hotkey", KEY_B)
			screen.add_child(shop)
			return screen
		"rpg_screen":
			var screen := Control.new()
			screen.name = "RpgScreen"
			screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_place(screen, Control.PRESET_FULL_RECT)
			var hero := PanelContainer.new()
			hero.name = "Hero"
			hero.theme_type_variation = "WindowPanel"
			var line := _box(false, "Row")
			line.add_theme_constant_override("separation", 10)
			hero.add_child(line)
			var face := PanelContainer.new()
			face.name = "Face"
			face.theme_type_variation = "InnerPanel"
			face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			face.add_child(_picture("people", 56, "Picture"))
			line.add_child(face)
			var bars := _box(true, "Bars")
			bars.add_theme_constant_override("separation", 4)
			bars.add_child(_label("Hero", "Accent", "Name"))
			var health := _make("health_bar")
			health.set("bound_to", "health")
			bars.add_child(health)
			var growth := _make("experience_bar")
			growth.set("bound_to", "experience")
			bars.add_child(growth)
			line.add_child(bars)
			_place(hero, Control.PRESET_TOP_LEFT, 12)
			screen.add_child(hero)
			var bag := _make("inventory")
			bag.visible = false
			bag.set("hotkey", KEY_I)
			var quick := PanelContainer.new()
			quick.name = "QuickSlots"
			quick.theme_type_variation = "WindowPanel"
			var row := _box(false, "Boxes")
			row.add_theme_constant_override("separation", 4)
			quick.add_child(row)
			for i in 6:
				var slot := _make("empty_slot" if i > 1 else "item_slot") as Button
				slot.name = "Box%d" % (i + 1)
				slot.custom_minimum_size = Vector2(52, 52)
				slot.shortcut = Shortcut.new()
				var press := InputEventKey.new()
				press.keycode = KEY_1 + i
				slot.shortcut.events = [press]
				slot.tooltip_text = "Shortcut: %d" % (i + 1)
				row.add_child(slot)
			var open_bag := _button("", "", "Bag")
			open_bag.icon = icon("folder")
			open_bag.expand_icon = true
			open_bag.custom_minimum_size = Vector2(52, 52)
			open_bag.tooltip_text = "Bag (I)"
			open_bag.pressed.connect(Callable(bag, "toggle"), CONNECT_PERSIST)
			row.add_child(open_bag)
			_place(quick, Control.PRESET_CENTER_BOTTOM, 12)
			screen.add_child(quick)
			screen.add_child(bag)
			return screen
		"pause_menu":
			var dim := PanelContainer.new()
			dim.name = "PauseMenu"
			var shade := StyleBoxFlat.new()
			shade.bg_color = Color(0, 0, 0, 0.55)
			dim.add_theme_stylebox_override("panel", shade)
			dim.set_script(Window_)
			for setting: Array in [["hotkey", KEY_ESCAPE], ["start_closed", true], ["open_effect", 6], ["draggable", false]]:
				dim.set(setting[0], setting[1])
			var center := CenterContainer.new()
			center.name = "Center"
			dim.add_child(center)
			var panel := PanelContainer.new()
			panel.name = "Box"
			panel.theme_type_variation = "WindowPanel"
			panel.custom_minimum_size.x = 300
			center.add_child(panel)
			var column := _box(true, "Buttons")
			column.add_theme_constant_override("separation", 10)
			panel.add_child(column)
			var title := _label("Paused", "Title", "Title")
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(title)
			column.add_child(HSeparator.new())
			for info: Array in [["Resume", "AccentButton"], ["Save", ""], ["Load", ""], ["Settings", ""], ["Main menu", ""]]:
				var button := _button(info[0], info[1])
				button.custom_minimum_size.y = 38
				column.add_child(button)
				if info[0] == "Resume":
					button.pressed.connect(Callable(dim, "close"), CONNECT_PERSIST)
			_place(dim, Control.PRESET_FULL_RECT)
			return dim
		"save_screen":
			var made := _window("Saves", 380, "SaveScreen")
			var slots := _box(true, "Slots")
			slots.add_theme_constant_override("separation", 6)
			for i in 3:
				var row := PanelContainer.new()
				row.name = "Slot%d" % (i + 1)
				row.theme_type_variation = "InnerPanel"
				var line := _box(false, "Row")
				row.add_child(line)
				var names := _box(true, "Texts")
				names.add_theme_constant_override("separation", 0)
				names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				names.add_child(_label("Slot %d" % (i + 1), "Accent", "Name"))
				names.add_child(_label("Empty", "Muted", "Time"))
				line.add_child(names)
				line.add_child(_button("Save", "", "Save"))
				line.add_child(_button("Load", "", "Load"))
				slots.add_child(row)
			made[1].add_child(_give(slots, "save_slots"))
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"event_window":
			var made := _window("Drought", 400, "EventWindow")
			var frame := PanelContainer.new()
			frame.name = "Frame"
			frame.theme_type_variation = "InnerPanel"
			var picture := _picture("wheat", 96, "Picture")
			picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			frame.add_child(picture)
			made[1].add_child(frame)
			var words := _label("No rain fell this year. The fields have dried up and people struggle to find bread. What shall we do?", "", "Text")
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			made[1].add_child(words)
			var choices := _box(true, "Choices")
			for info: Array in [["Open the granaries (−100 gold)", "AccentButton", "Choice1"], ["Let the people endure (−5 prestige)", "", "Choice2"]]:
				var choice := _button(info[0], info[1], info[2])
				choice.custom_minimum_size.y = 36
				choice.pressed.connect(Callable(made[0], "close"), CONNECT_PERSIST)
				choices.add_child(choice)
			made[1].add_child(choices)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"character_window":
			var made := _window("Character", 420, "CharacterWindow")
			made[0].set("hotkey", KEY_C)
			var line := _box(false, "Top")
			line.add_theme_constant_override("separation", 12)
			made[1].add_child(line)
			var face := _make("portrait")
			line.add_child(face)
			var stats := GridContainer.new()
			stats.name = "Stats"
			stats.columns = 2
			stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for row: Array in [["Strength", "12"], ["Agility", "8"], ["Intelligence", "10"], ["Defense", "6"], ["Level", "3"]]:
				var key_label := _label(row[0], "Muted", _ascii(row[0]) + "Name")
				key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				stats.add_child(key_label)
				var value_label := _label(row[1], "", _ascii(row[0]))
				value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				stats.add_child(value_label)
			line.add_child(stats)
			made[1].add_child(_label("Equipped", "Accent", "EquippedTitle"))
			var gear := _box(false, "Equipped")
			for slot_name: String in ["Helmet", "Armor", "Weapon", "Shield", "Ring"]:
				var slot := _make("empty_slot")
				slot.name = _ascii(slot_name)
				slot.tooltip_text = slot_name
				gear.add_child(slot)
			made[1].add_child(gear)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"quest_list":
			var made := _window("Quests", 360, "QuestList")
			made[0].set("hotkey", KEY_J)
			for info: Array in [["Go to the village", "Talk to the old man.", true], ["Drive off the wolves", "Defeat 5 wolves in the forest. (2/5)", false], ["Repair the sword", "Take 3 iron to the blacksmith.", false]]:
				var row := PanelContainer.new()
				row.name = _ascii(info[0])
				row.theme_type_variation = "InnerPanel"
				var line := _box(false, "Row")
				row.add_child(line)
				var mark := CheckBox.new()
				mark.name = "Done"
				mark.button_pressed = info[2]
				mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				line.add_child(mark)
				var words := _box(true, "Texts")
				words.add_theme_constant_override("separation", 0)
				words.add_child(_label(info[0], "Accent" if not info[2] else "Muted", "Title"))
				words.add_child(_label(info[1], "Muted", "Description"))
				line.add_child(words)
				made[1].add_child(row)
			_place(made[0], Control.PRESET_CENTER_RIGHT, 12)
			return made[0]
		"merchant":
			var made := _window("Merchant", 380, "Merchant")
			made[1].add_child(_counter("money", 120, "Gold", "Gold"))
			var grid := GridContainer.new()
			grid.name = "Goods"
			grid.columns = 4
			_give(grid, "list")
			for info: Array in [["sword", "Sword", 50], ["shield", "Shield", 40], ["heart", "Potion", 15], ["key", "Key", 25], ["book", "Spell book", 80], ["letter", "Map", 30]]:
				var slot := _button("", "Slot", _ascii(info[1]))
				slot.icon = icon(info[0])
				slot.expand_icon = true
				slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				slot.custom_minimum_size = Vector2(80, 88)
				_give(slot, "cost_button", {"title": info[1], "cost": info[2], "text_format": "{title}\n{cost} gold", "cost_value": "gold"})
				grid.add_child(slot)
			made[1].add_child(grid)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"factory_top":
			var bar := PanelContainer.new()
			bar.name = "TopBar"
			bar.theme_type_variation = "TopBar"
			var line := _box(false, "Row")
			line.add_theme_constant_override("separation", 22)
			bar.add_child(line)
			for info: Array in [["money", 5000, "Money", 0], ["iron", 120, "Iron", 4], ["gear", 30, "Gears", 1], ["oil", 60, "Oil", 2], ["lightning", 80, "Energy", 0]]:
				line.add_child(_counter(info[0], info[1], _ascii(info[2]), info[2], info[3]))
			line.add_child(_gap())
			line.add_child(_make("time_buttons"))
			_place(bar, Control.PRESET_TOP_WIDE)
			return bar
		"machine_panel":
			var panel := PanelContainer.new()
			panel.name = "MachinePanel"
			panel.theme_type_variation = "WindowPanel"
			panel.custom_minimum_size.x = 260
			var column := _box(true, "Layout")
			panel.add_child(column)
			var top := _box(false, "Top")
			top.add_child(_picture("factory", 40, "Icon"))
			var names := _box(true, "Names")
			names.add_theme_constant_override("separation", 0)
			names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			names.add_child(_label("Press machine", "Title", "Name"))
			names.add_child(_label("Iron → Gears", "Muted", "Recipe"))
			top.add_child(names)
			var state := _make("tag")
			state.name = "Status"
			state.get_node("Text").text = "Working"
			top.add_child(state)
			column.add_child(top)
			column.add_child(HSeparator.new())
			for info: Array in [["Energy", 70.0], ["Production", 45.0]]:
				var row := _make("experience_bar")
				row.name = _ascii(info[0])
				row.get_node("Level").name = "Name"
				row.get_node("Name").text = info[0]
				row.get_node("Name").custom_minimum_size.x = 64
				row.set("value", info[1])
				row.set("text_format", "{percent}%")
				row.get_node("Bar/Text").text = "%d%%" % int(info[1])
				column.add_child(row)
			var buttons := _box(false, "Buttons")
			for title: String in ["Pause", "Upgrade"]:
				var button := _button(title)
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				buttons.add_child(button)
			column.add_child(buttons)
			_place(panel, Control.PRESET_CENTER_RIGHT, 12)
			return panel
		"production_window":
			var made := _window("Production", 420, "ProductionWindow")
			for recipe: Array in [[[["iron", "2"]], "gear", "Gears"], [[["iron", "1"], ["oil", "1"]], "hammer", "Tool"]]:
				var row := PanelContainer.new()
				row.name = _ascii(recipe[2])
				row.theme_type_variation = "InnerPanel"
				var line := _box(false, "Row")
				line.add_theme_constant_override("separation", 8)
				row.add_child(line)
				for need: Array in recipe[0]:
					var pair := _box(false, "Input")
					pair.add_theme_constant_override("separation", 2)
					pair.add_child(_picture(need[0], 28, "Icon"))
					pair.add_child(_label("×" + need[1], "Muted", "Count"))
					line.add_child(pair)
				line.add_child(_label("→", "Accent", "Arrow"))
				var product := _box(false, "Product")
				product.add_child(_picture(recipe[1], 32, "Icon"))
				product.add_child(_label(recipe[2], "", "Name"))
				line.add_child(product)
				var bar := ProgressBar.new()
				bar.name = "Progress"
				bar.theme_type_variation = "ExperienceBar"
				bar.value = 60 if recipe[2] == "Gears" else 0
				bar.show_percentage = false
				bar.custom_minimum_size = Vector2(80, 14)
				bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				line.add_child(bar)
				line.add_child(_button("Produce", "AccentButton", "Produce"))
				made[1].add_child(row)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"storage_window":
			var made := _window("Storage", 300, "StorageWindow")
			for info: Array in [["money", 5000, "Money"], ["iron", 120, "Iron"], ["gear", 30, "Gears"], ["oil", 60, "Oil"], ["lightning", 80, "Energy"]]:
				var row := PanelContainer.new()
				row.name = _ascii(info[2]) + "Row"
				row.theme_type_variation = "InnerPanel"
				var line := _box(false, "Row")
				row.add_child(line)
				var title := _label(info[2], "Muted", "Name")
				title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var counter := _counter(info[0], info[1], _ascii(info[2]), info[2])
				line.add_child(counter)
				line.move_child(counter, 0)
				counter.get_node("Number").size_flags_horizontal = Control.SIZE_EXPAND_FILL
				counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				counter.get_node("Icon").add_sibling(title)
				made[1].add_child(row)
			_place(made[0], Control.PRESET_CENTER_LEFT, 12)
			return made[0]
		"factory_screen":
			var screen := Control.new()
			screen.name = "FactoryScreen"
			screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_place(screen, Control.PRESET_FULL_RECT)
			screen.add_child(_make("factory_top"))
			screen.add_child(_make("machine_panel"))
			var making := _make("production_window")
			making.visible = false
			making.set("hotkey", KEY_U)
			var store := _make("storage_window")
			store.visible = false
			store.set("hotkey", KEY_D)
			var menu := _box(false, "Menu")
			menu.add_theme_constant_override("separation", 6)
			for info: Array in [["Production", "hammer", making, "U"], ["Storage", "folder", store, "D"], ["Research", "flask", null, ""], ["Build", "factory", null, ""]]:
				var button := _button(info[0], "", _ascii(info[0]))
				button.icon = icon(info[1])
				button.expand_icon = true
				button.add_theme_constant_override("icon_max_width", 20)
				button.custom_minimum_size = Vector2(118, 38)
				if info[2]:
					button.tooltip_text = "%s (%s)" % [info[0], info[3]]
					button.pressed.connect(Callable(info[2], "toggle"), CONNECT_PERSIST)
				menu.add_child(button)
			_place(menu, Control.PRESET_CENTER_BOTTOM, 12)
			screen.add_child(menu)
			screen.add_child(making)
			screen.add_child(store)
			return screen
		"window":
			var made := _window("Window", 360)
			made[1].add_child(_label("Put the content here."))
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"top_bar":
			var bar := PanelContainer.new()
			bar.name = "TopBar"
			bar.theme_type_variation = "TopBar"
			var line := _box(false, "Row")
			line.add_theme_constant_override("separation", 24)
			bar.add_child(line)
			for info: Array in [["money", 250, "Gold", "Gold", 25], ["people", 47000, "Population", "Population", 0], ["sword", 12000, "Soldiers", "Soldiers", 0], ["crown", 35, "Prestige", "Prestige", 0]]:
				line.add_child(_counter(info[0], info[1], info[2], info[3], info[4]))
			line.add_child(_gap())
			line.add_child(_make("time_buttons"))
			_place(bar, Control.PRESET_TOP_WIDE)
			return bar
		"main_menu":
			var holder := CenterContainer.new()
			holder.name = "MainMenu"
			var panel := PanelContainer.new()
			panel.name = "Box"
			panel.theme_type_variation = "WindowPanel"
			panel.custom_minimum_size.x = 320
			holder.add_child(panel)
			var column := _box(true, "Buttons")
			column.add_theme_constant_override("separation", 12)
			panel.add_child(column)
			var title := _label("Name of the Game", "Title", "GameName")
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(title)
			column.add_child(HSeparator.new())
			for info: Array in [["New game", "AccentButton"], ["Resume", ""], ["Settings", ""], ["Quit", ""]]:
				var button := _button(info[0], info[1])
				button.custom_minimum_size.y = 40
				column.add_child(button)
			_place(holder, Control.PRESET_FULL_RECT)
			return holder
		"confirm_window":
			var made := _window("Are you sure?", 340, "ConfirmWindow")
			var question := _label("Are you sure you want to do this?", "", "Question")
			question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			made[1].add_child(question)
			var line := _box(false, "Buttons")
			line.alignment = BoxContainer.ALIGNMENT_END
			line.add_child(_button("Yes", "AccentButton"))
			line.add_child(_button("No"))
			made[1].add_child(line)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"info_box":
			var panel := PanelContainer.new()
			panel.name = "InfoBox"
			panel.theme_type_variation = "WindowPanel"
			panel.custom_minimum_size.x = 300
			var column := _box(true, "Layout")
			panel.add_child(column)
			var top := _box(false, "Top")
			top.add_child(_picture("flag", 48, "Flag"))
			var names := _box(true, "Names")
			names.add_theme_constant_override("separation", 0)
			names.add_child(_label("Province name", "Title", "ProvinceName"))
			names.add_child(_label("Country name", "Muted", "CountryName"))
			names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(names)
			var close := _button("×", "FlatButton", "Close")
			close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			top.add_child(close)
			column.add_child(top)
			column.add_child(HSeparator.new())
			var grid := GridContainer.new()
			grid.name = "Info"
			grid.columns = 2
			for row: Array in [["Population", "12,000"], ["Income", "+5 gold"], ["Soldiers", "800"], ["Building", "3"]]:
				var key_label := _label(row[0], "Muted", _ascii(row[0]) + "Name")
				key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_child(key_label)
				var value_label := _label(row[1], "", _ascii(row[0]))
				value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				grid.add_child(value_label)
			column.add_child(grid)
			var line := _box(false, "Buttons")
			for title: String in ["Buildings", "Recruit"]:
				var button := _button(title)
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				line.add_child(button)
			column.add_child(line)
			_place(panel, Control.PRESET_BOTTOM_LEFT, 12)
			return _give(panel, "province_info")
		"building_window", "inventory":
			var shop := key == "building_window"
			var made := _window("Buildings" if shop else "Bag", 380 if shop else 340, "BuildingWindow" if shop else "Bag")
			var grid := GridContainer.new()
			grid.name = "Boxes"
			grid.columns = 4 if shop else 5
			_give(grid, "list", {"min_boxes": 0 if shop else 15})
			made[1].add_child(grid)
			var things := [["market", "Market", 100], ["castle", "Castle", 400], ["wheat", "Farm", 80], ["sword", "Barracks", 200], ["ship", "Harbor", 300], ["book", "School", 150], ["tree", "Lumber camp", 60], ["hammer", "Workshop", 180]]
			if not shop:
				things = [["sword", "", 0], ["shield", "", 0], ["key", "", 0], ["heart", "", 0], ["letter", "", 0]]
				for i in 10:
					things.append(["", "", 0])
			for i in things.size():
				var thing: Array = things[i]
				var slot := _button("%s\n%d gold" % [thing[1], thing[2]] if shop else "", "Slot", _ascii(thing[1]) if thing[1] else "Box%d" % (i + 1))
				slot.custom_minimum_size = Vector2(80, 88) if shop else Vector2(56, 56)
				if thing[0]:
					slot.icon = icon(thing[0])
				slot.expand_icon = true
				slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if shop else VERTICAL_ALIGNMENT_CENTER
				if shop:
					_give(slot, "cost_button", {"title": thing[1], "cost": thing[2], "text_format": "{title}\n{cost} gold", "cost_value": "gold"})
				else:
					if thing[0]:
						var count := _label("1", "", "Count")
						count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 3)
						count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
						count.grow_vertical = Control.GROW_DIRECTION_BEGIN
						count.add_theme_font_size_override("font_size", 12)
						count.add_theme_constant_override("outline_size", 4)
						count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
						count.add_theme_color_override("font_color", Color.WHITE)
						slot.add_child(count)
					var thing_icon: Texture2D = icon(thing[0]) if thing[0] else null
					_give(slot, "item_slot", {"picture": thing_icon, "count": 1 if thing[0] else 0})
				grid.add_child(slot)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"settings":
			var made := _window("Settings", 360, "Settings")
			for title: String in ["Sound", "Music"]:
				var row := _make("setting_row")
				row.name = _ascii(title)
				row.set("title", title)
				row.get_node("Name").text = title
				made[1].add_child(row)
			var check := CheckBox.new()
			check.name = "Fullscreen"
			check.text = "Fullscreen"
			made[1].add_child(check)
			var line := _box(false, "LanguageRow")
			var language := _label("Language", "", "LanguageText")
			language.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(language)
			var choice := OptionButton.new()
			choice.name = "Language"
			choice.add_item("English")
			choice.add_item("Deutsch")
			choice.selected = 0
			line.add_child(choice)
			made[1].add_child(line)
			_place(made[0], Control.PRESET_CENTER)
			return made[0]
		"speech":
			var panel := PanelContainer.new()
			panel.name = "Speech"
			panel.theme_type_variation = "WindowPanel"
			panel.custom_minimum_size.y = 130
			var line := _box(false, "Row")
			line.add_theme_constant_override("separation", 16)
			panel.add_child(line)
			var face := PanelContainer.new()
			face.name = "Face"
			face.theme_type_variation = "InnerPanel"
			face.add_child(_picture("people", 88, "Picture"))
			line.add_child(face)
			var column := _box(true, "Texts")
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_child(_label("Speaker", "Accent", "Speaker"))
			var words := _label("Hello, traveler! Write what they say here.", "", "Words")
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.size_flags_vertical = Control.SIZE_EXPAND_FILL
			column.add_child(words)
			var next := _button("Continue ›", "AccentButton", "Continue")
			next.size_flags_horizontal = Control.SIZE_SHRINK_END
			column.add_child(next)
			line.add_child(column)
			_place(panel, Control.PRESET_BOTTOM_WIDE, 12)
			return panel
		"notice":
			var panel := PanelContainer.new()
			panel.name = "Notice"
			panel.theme_type_variation = "WindowPanel"
			var line := _box(false, "Row")
			panel.add_child(line)
			line.add_child(_picture("bell", 32, "Icon"))
			var column := _box(true, "Texts")
			column.add_theme_constant_override("separation", 2)
			column.add_child(_label("Notice", "Accent", "Title"))
			var words := _label("A new event happened.", "", "Text")
			words.custom_minimum_size.x = 220
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			column.add_child(words)
			line.add_child(column)
			_place(panel, Control.PRESET_BOTTOM_RIGHT, 12)
			return panel
	var made: Control = extra().make(key)
	if made:
		return made
	push_error("Unknown part: " + key)
	return Control.new()


## Nodes inside the part, except the hidden inner parts of buttons (such as the drop-down list).
static func descendants(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child in node.get_children():
		found.append(child)
		found.append_array(descendants(child))
	return found


## Saves the part as a scene file. Every inner node is owned by the scene.
static func save(key: String) -> Error:
	var node := build(key)
	for child in descendants(node):
		child.owner = node
	var scene := PackedScene.new()
	var error := scene.pack(node)
	node.free()
	if error != OK:
		return error
	DirAccess.make_dir_recursive_absolute(FOLDER)
	return ResourceSaver.save(scene, file_of(key))
