@tool
## Everything the UI Kit panel shows that can be changed in its Definitions window: tabs, groups, parts, panels, folders,
## events, actions, new scenes, screens, icon folders and palettes. The lists of the theme are in theme_lists.gd,
## those of the Icon Maker in icon_shapes.gd, those of the Panel Maker in panel_blocks.gd.
extends RefCounted

const P := "res://addons/ui_kit/icons/"
const BACK := Color("#3d4a3a")

## The tabs of the UI Kit.
const TABS := {
	"file": "kit_tabs", "title": "Tabs", "least": 1,
	"about": "The tabs of the UI Kit, in this order. More tabs with parts can be added (HUD, menus...); a tab you never use can be deleted.",
	"first": {
		"basics": {"name": "Basics", "help": "How does it work?\n• Click a part: it goes inside the selected box.\n• Or drag it to the scene.\n• Boxes (panel, column...) arrange what is inside them.\n• Select a button and press Write code at the top.\n• Parts in the Part tab know their own job: their settings are in the Inspector (on the right).\n• Decorated ready-made ones are in the Part and Panel tabs.\n• Use the Theme tab for the look."},
		"part": {"name": "Part", "pictures": true, "mine": true, "about": "Decorated ready-made parts: the built-in panels are made of these. Click or drag; it goes inside the selected box. Then change its text and icon."},
		"panel": {"name": "Panel", "shows": "panels", "pictures": true, "about": "Open a folder for your type of game. You can save your own panels to a folder too."},
		"values": {"name": "Values", "shows": "values", "about": "All values of the game are variables in one file: game/values.gd. This is a list of them; select a counter, bar or text in the scene and press Bind, and the screen updates by itself as the value changes.", "help": "In code:\n• Game.gold += 50\n• if Game.gold >= 100:\n• Game.spend(\"gold\", 100)  → spends if there is enough\n• Game.notify(\"Title\", \"text\")\n• Game.save_game(1)  /  Game.load_game(1)\n\nWrite {gold} in a text and bind it to show the value. For lists: @export var bag: Array = []"},
		"theme": {"name": "Theme", "shows": "theme", "about": "The theme colors the whole interface at once. It is saved to res://ui/theme.tres; every scene that uses that file changes right away."},
		"icon": {"name": "Icon", "shows": "icons", "about": "Click an icon: it goes on the selected button or picture. If nothing is selected it is added as a picture. You can also drag it to the Icon / Texture box in the Inspector."},
		"draw": {"name": "Draw", "shows": "draw"},
	},
	"columns": [
		{"key": "shows", "title": "Shows", "type": "choice", "start": "parts", "options": {"parts": "Parts", "panels": "Panels in folders", "values": "Values of the game", "theme": "Theme", "icons": "Icons", "draw": "Drawing"}, "again": true},
		{"key": "about", "title": "Text at the top", "type": "long", "start": ""},
		{"key": "help", "title": "Text at the bottom", "type": "long", "start": ""},
		{"key": "pictures", "title": "With pictures", "type": "flag", "start": false, "tip": "Every part is shown as it looks", "only": ["shows", ["parts", "panels"]]},
		{"key": "wide", "title": "Side by side", "type": "number", "start": 2, "low": 1, "high": 6, "step": 1, "only": ["shows", ["parts"]]},
		{"key": "mine", "title": "Parts you saved here", "type": "flag", "start": false, "only": ["shows", ["parts"]]},
	],
}

const GROUPS := {
	"file": "kit_groups", "title": "Groups of parts",
	"about": "Headings under which the parts stand, and the tab they are in.",
	"first": {
		"text": {"name": "Text and buttons", "tab": "basics"},
		"settings": {"name": "Settings", "tab": "basics"},
		"boxes": {"name": "Boxes and layout", "tab": "basics"},
		"ready": {"name": "Ready-made parts", "tab": "part"},
	},
	"columns": [
		{"key": "tab", "title": "In the tab", "type": "one", "start": "part", "records": "kit_tabs"},
		{"key": "color", "title": "Color of the heading", "type": "color", "start": Color("#9fc6ff")},
	],
}

const PARTS := {
	"file": "kit_parts", "title": "Parts",
	"about": "What the parts tabs offer. Right click a part in a tab: change how it looks and works, rename, move or delete it.",
	"first": {
		"text": {"name": "Text", "about": "Plain text (Label)", "group": "text", "engine_icon": "Label"},
		"title": {"name": "Title", "about": "Large text (Label, Title type)", "group": "text", "engine_icon": "Label"},
		"button": {"name": "Button", "about": "A button to press (Button). Select it and press Write code to open its script.", "group": "text", "engine_icon": "Button"},
		"icon_button": {"name": "Icon button", "about": "Square button with only an icon", "group": "text", "engine_icon": "Button"},
		"picture": {"name": "Picture", "about": "Picture or icon (TextureRect)", "group": "text", "engine_icon": "TextureRect"},
		"bar": {"name": "Bar", "about": "A bar that fills up: health, loading... (ProgressBar)", "group": "settings", "engine_icon": "ProgressBar"},
		"slider": {"name": "Slider", "about": "For settings such as sound (HSlider)", "group": "settings", "engine_icon": "HSlider"},
		"checkbox": {"name": "Checkbox", "about": "On / off (CheckBox)", "group": "settings", "engine_icon": "CheckBox"},
		"dropdown": {"name": "Drop-down", "about": "Drop-down list (OptionButton)", "group": "settings", "engine_icon": "OptionButton"},
		"text_field": {"name": "Text field", "about": "A box the player types in (LineEdit)", "group": "settings", "engine_icon": "LineEdit"},
		"panel": {"name": "Panel", "about": "A box with a painted background. Put parts inside.", "group": "boxes", "engine_icon": "PanelContainer"},
		"inner_panel": {"name": "Inner panel", "about": "Dark box inside a panel", "group": "boxes", "engine_icon": "PanelContainer"},
		"column": {"name": "Column", "about": "Arranges its contents from top to bottom (VBoxContainer)", "group": "boxes", "engine_icon": "VBoxContainer"},
		"row": {"name": "Row", "about": "Arranges its contents side by side (HBoxContainer)", "group": "boxes", "engine_icon": "HBoxContainer"},
		"grid": {"name": "Grid", "about": "Arranges in rows (GridContainer)", "group": "boxes", "engine_icon": "GridContainer"},
		"tabs": {"name": "Tabs", "about": "Page with tabs (TabContainer)", "group": "boxes", "engine_icon": "TabContainer"},
		"scroll_area": {"name": "Scroll area", "about": "Scrolls what does not fit (ScrollContainer)", "group": "boxes", "engine_icon": "ScrollContainer"},
		"spacer": {"name": "Spacer", "about": "Leaves a gap and pushes the others away", "group": "boxes", "engine_icon": "Control"},
		"item_slot": {"name": "Item slot", "about": "Item slot with an icon, count at the bottom right", "group": "ready"},
		"empty_slot": {"name": "Empty slot", "about": "Empty item slot", "group": "ready"},
		"building_box": {"name": "Building box", "about": "Box with an icon, name and cost", "group": "ready"},
		"resource_counter": {"name": "Resource counter", "about": "Icon, number and increase: gold, population...", "group": "ready"},
		"health_bar": {"name": "Health bar", "about": "Red bar with a heart icon and a number inside", "group": "ready"},
		"experience_bar": {"name": "Experience bar", "about": "Level and a yellow bar that fills up", "group": "ready"},
		"cost_button": {"name": "Cost button", "about": "Buy button with a coin icon", "group": "ready"},
		"accent_button": {"name": "Large button", "about": "Main button that stands out: Start, Confirm...", "group": "ready"},
		"icon_text_button": {"name": "Icon + text", "about": "Button with an icon on the left and text next to it", "group": "ready"},
		"close_button": {"name": "Close button", "about": "The × in the corner", "group": "ready"},
		"title_bar": {"name": "Title bar", "about": "Window title and ×", "group": "ready"},
		"section_title": {"name": "Section title", "about": "Small colored title with a line under it", "group": "ready"},
		"info_row": {"name": "Info row", "about": "Name on the left, value on the right: Population 12,000", "group": "ready"},
		"setting_row": {"name": "Setting row", "about": "Name, slider and value", "group": "ready"},
		"tab_buttons": {"name": "Tab buttons", "about": "Buttons where selecting one releases the others", "group": "ready"},
		"portrait": {"name": "Portrait", "about": "Framed face picture and name", "group": "ready"},
		"search_box": {"name": "Search box", "about": "Text field with a magnifier", "group": "ready"},
		"time_buttons": {"name": "Time buttons", "about": "Date, pause and speed buttons", "group": "ready"},
		"tag": {"name": "Tag", "about": "Small colored badge: New, x2...", "group": "ready"},
		"value_text": {"name": "Value text", "about": "Shows a value from the store: Gold: {gold}", "group": "ready"},
		"box_list": {"name": "Box list", "about": "Boxes multiplied from a list: fill([...])", "group": "ready"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "group", "title": "Group", "type": "one", "start": "ready", "records": "kit_groups"},
		{"key": "scene", "title": "Its scene", "type": "file", "start": "", "filter": "*.tscn ; Scene", "none": "as it came", "tip": "Any scene whose top is an interface node. Empty: the one that came with the editor"},
		{"key": "engine_icon", "title": "Small icon", "type": "text", "start": "", "tip": "Name of an icon of Godot (Button, Label, Node...), shown in tabs without pictures"},
		{"key": "icon", "title": "... or a picture", "type": "icon", "start": null},
		{"key": "on_top", "title": "Always on top", "type": "flag", "start": false, "tip": "Goes to the top of the interface as panels do, not into the selected box"},
	],
}

const PANELS := {
	"file": "kit_panels", "title": "Panels",
	"about": "Ready-made panels. The folders say in which of them a panel stands.",
	"first": {
		"strategy_screen": {"name": "Strategy screen", "about": "Full screen: top bar, time, info box, minimap spot, menu buttons and building window"},
		"rpg_screen": {"name": "RPG screen", "about": "Full screen: portrait, health and experience, quick slots, bag (I key)"},
		"window": {"name": "Window", "about": "Window with a title that can be closed and dragged"},
		"top_bar": {"name": "Top bar", "about": "Gold, population, soldiers and date"},
		"main_menu": {"name": "Main menu", "about": "Game name and four buttons"},
		"confirm_window": {"name": "Yes / No", "about": "Are you sure? question"},
		"info_box": {"name": "Info box", "about": "Info on a province or unit at the bottom left"},
		"building_window": {"name": "Building window", "about": "Building buttons with icons"},
		"inventory": {"name": "Bag", "about": "Item slots"},
		"settings": {"name": "Settings", "about": "Sound, fullscreen, language"},
		"speech": {"name": "Speech box", "about": "Face picture, text and a Continue button"},
		"notice": {"name": "Notice", "about": "Short message at the bottom right"},
		"pause_menu": {"name": "Pause menu", "about": "Opens with Esc: resume, save, settings, main menu"},
		"save_screen": {"name": "Save screen", "about": "Three save slots: saving and loading work by themselves"},
		"event_window": {"name": "Event window", "about": "Event with a picture and choices: drought, revolt..."},
		"character_window": {"name": "Character window", "about": "Portrait, stats and equipped items (C key)"},
		"quest_list": {"name": "Quest list", "about": "Quests to do (J key)"},
		"merchant": {"name": "Merchant", "about": "Buying items with gold"},
		"factory_screen": {"name": "Factory screen", "about": "Full screen: resource bar, machine panel, production and storage windows"},
		"production_window": {"name": "Production window", "about": "Recipes: inputs → product, progress bar"},
		"storage_window": {"name": "Storage window", "about": "Count of every resource"},
		"machine_panel": {"name": "Machine panel", "about": "Status, energy and production of the machine"},
		"loading_screen": {"name": "Loading screen", "about": "Full screen: loading bar and a tip"},
		"game_over": {"name": "Game over", "about": "You lost: score, try again"},
		"victory_screen": {"name": "Victory screen", "about": "You won: stars, score, continue"},
		"name_entry": {"name": "Name entry", "about": "Asks for the player's name"},
		"difficulty_selection": {"name": "Difficulty selection", "about": "Easy, medium, hard"},
		"controls": {"name": "Controls", "about": "The keys and what they do"},
		"credits": {"name": "Credits", "about": "List of the makers"},
		"high_scores": {"name": "High scores", "about": "The highest scores"},
		"tutorial_tip": {"name": "Tutorial tip", "about": "Guiding box that appears at the top"},
		"country_panel": {"name": "Country panel", "about": "Flag, ruler, info on the country"},
		"diplomacy_window": {"name": "Diplomacy", "about": "Relations with countries: war, peace, alliance"},
		"army_panel": {"name": "Army panel", "about": "Units, morale, attack / retreat"},
		"recruitment": {"name": "Recruitment", "about": "Buying units with gold"},
		"research_list": {"name": "Research", "about": "Technologies and their progress"},
		"tax_settings": {"name": "Taxes and budget", "about": "Tax sliders, income and expenses"},
		"trade_window": {"name": "Trade", "about": "Prices of goods, buy / sell"},
		"event_log": {"name": "Event log", "about": "List of dated news"},
		"war_status": {"name": "War status", "about": "Strength of the two sides and the war score"},
		"map_modes": {"name": "Map modes", "about": "Political, terrain, resource... buttons"},
		"power_ranking": {"name": "Power ranking", "about": "Rank and score of the countries"},
		"country_selection": {"name": "Country selection", "about": "Screen for picking a country at the start"},
		"spell_bar": {"name": "Spell bar", "about": "Spells at the bottom center with mana costs and keys"},
		"boss_health": {"name": "Boss health", "about": "Health bar of a big enemy at the top"},
		"item_card": {"name": "Item card", "about": "Name, rarity and stats of the item"},
		"blacksmith": {"name": "Blacksmith", "about": "Making items from materials"},
		"chest": {"name": "Chest", "about": "Items found, take all"},
		"death_screen": {"name": "Death screen", "about": "Respawn, main menu"},
		"level_up": {"name": "Level up", "about": "Celebration and new points"},
		"party_panel": {"name": "Party", "about": "Health and mana of the companions"},
		"effects": {"name": "Effects", "about": "Healing / poison icons at the top with their time"},
		"skills": {"name": "Skills", "about": "Spending skill points"},
		"world_map": {"name": "World map", "about": "Map picture and markers"},
		"dialogue_choices": {"name": "Dialogue choices", "about": "Three answers in a conversation"},
		"build_menu": {"name": "Build menu", "about": "Raising buildings with money"},
		"technology_research": {"name": "Research lab", "about": "Technologies and their time"},
		"energy_panel": {"name": "Energy", "about": "Production, consumption, power plants"},
		"orders": {"name": "Orders", "about": "Customer requests, reward, deliver"},
		"transport_lines": {"name": "Transport lines", "about": "Routes, speed and status"},
		"workers": {"name": "Workers", "about": "Assigning workers to buildings"},
		"market_prices": {"name": "Market prices", "about": "Product prices and their change"},
		"production_chart": {"name": "Production chart", "about": "Made per minute"},
		"alerts": {"name": "Alerts", "about": "Stopped machines, full storages"},
		"machine_list": {"name": "Machines", "about": "Status of all machines"},
		"goals": {"name": "Goals", "about": "Level goals and their progress"},
		"environment_panel": {"name": "Environment", "about": "Pollution and people's happiness"},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "scene", "title": "Its scene", "type": "file", "start": "", "filter": "*.tscn ; Scene", "none": "as it came", "tip": "Any scene whose top is an interface node. Empty: the one that came with the editor"},
	],
}

const FOLDERS := {
	"file": "kit_folders", "title": "Panel folders",
	"about": "Folders of the Panel tab. Panels you save into one are shown there as well.",
	"first": {
		"general": {"name": "General", "icon": P + "folder.svg", "about": "Menus and windows useful in every game.", "values": "",
			"panels": ["main_menu", "pause_menu", "save_screen", "settings", "confirm_window", "loading_screen", "game_over", "victory_screen", "name_entry", "difficulty_selection", "controls", "high_scores", "tutorial_tip", "credits", "window", "notice"]},
		"strategy": {"name": "Strategy", "icon": P + "flag.svg", "about": "Map games: countries, armies, diplomacy, economy.", "values": "Gold = 250\nPopulation = 47000\nSoldiers = 12000\nPrestige = 35",
			"panels": ["strategy_screen", "top_bar", "country_panel", "info_box", "building_window", "event_window", "diplomacy_window", "army_panel", "recruitment", "war_status", "research_list", "tax_settings", "trade_window", "event_log", "power_ranking", "map_modes", "country_selection"]},
		"rpg": {"name": "RPG", "icon": P + "sword.svg", "about": "Hero games: health, spells, bag, quests, merchant.", "values": "Health = 90\nMana = 40\nGold = 120\nExperience = 45",
			"panels": ["rpg_screen", "inventory", "character_window", "quest_list", "merchant", "speech", "dialogue_choices", "spell_bar", "boss_health", "party_panel", "effects", "item_card", "chest", "blacksmith", "skills", "world_map", "level_up", "death_screen"]},
		"factory": {"name": "Factory", "icon": P + "factory.svg", "about": "Production games: machines, recipes, storage, energy, orders.", "values": "Money = 5000\nIron = 120\nGears = 30\nOil = 60\nEnergy = 80",
			"panels": ["factory_screen", "production_window", "storage_window", "machine_panel", "build_menu", "machine_list", "energy_panel", "orders", "transport_lines", "workers", "technology_research", "market_prices", "production_chart", "alerts", "goals", "environment_panel"]},
	},
	"columns": [
		{"key": "icon", "title": "Icon", "type": "icon", "start": P + "folder.svg"},
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "panels", "title": "Panels in it", "type": "several", "start": [], "records": "kit_panels"},
		{"key": "values", "title": "Its values", "type": "long", "start": "", "tip": "One in a line, with what it starts with:\nGold = 250\nOne click adds them to game/values.gd"},
	],
}

## What "Write code" can catch. The first one that fits the node is offered on the big button.
const EVENTS := {
	"file": "kit_events", "title": "Events",
	"about": "What \"Write code\" can catch. The first one that fits the selected part is on the button, the others are in the small menu next to it.",
	"first": {
		"bought": {"name": "is bought", "signal": "bought", "own": true},
		"day_passed": {"name": "passes a day", "signal": "day_passed", "gives": "day: int, month: int, year: int", "own": true},
		"emptied": {"name": "reaches zero", "signal": "emptied", "own": true},
		"page_changed": {"name": "changes tab", "signal": "tab_changed", "gives": "index: int", "own": true},
		"changed": {"name": "changes", "signal": "changed", "gives": "value", "own": true},
		"item_selected": {"name": "changes selection", "node": "OptionButton", "signal": "item_selected", "gives": "index: int"},
		"toggled": {"name": "is checked or unchecked", "node": "CheckBox, CheckButton", "signal": "toggled", "gives": "is_on: bool"},
		"pressed": {"name": "is pressed", "node": "BaseButton", "signal": "pressed"},
		"value_changed": {"name": "changes value", "node": "Slider, SpinBox", "signal": "value_changed", "gives": "value: float"},
		"text_submitted": {"name": "receives Enter", "node": "LineEdit", "signal": "text_submitted", "gives": "text: String"},
		"tab_changed": {"name": "changes tab", "node": "TabContainer", "signal": "tab_changed", "gives": "tab: int"},
		"text_changed": {"name": "is typed in", "node": "LineEdit", "signal": "text_changed", "gives": "text: String"},
		"mouse_entered": {"name": "is touched by the mouse", "node": "Control", "signal": "mouse_entered"},
		"mouse_exited": {"name": "is left by the mouse", "node": "Control", "signal": "mouse_exited"},
		"visibility_changed": {"name": "is shown or hidden", "node": "Control", "signal": "visibility_changed"},
	},
	"columns": [
		{"key": "signal", "title": "Signal", "type": "text", "start": "pressed", "tip": "Its name in Godot (Node > Signals)"},
		{"key": "node", "title": "Of these nodes", "type": "text", "start": "Control", "tip": "Classes with commas between them: Slider, SpinBox"},
		{"key": "own", "title": "Of parts with a script", "type": "flag", "start": false, "tip": "On: every part whose own script has this signal"},
		{"key": "gives", "title": "What the function gets", "type": "text", "start": "", "tip": "value: float"},
		{"key": "code", "title": "Code written into it", "type": "long", "start": "print(\"{node} {when}\")", "tip": "{node}: name of the part, {when}: name of the event"},
	],
}

## What pressing a button can do to another part of the scene.
const ACTIONS := {
	"file": "kit_actions", "title": "On press",
	"about": "What a button can do to another part of the scene without any code: a function of that part.",
	"first": {
		"toggle": {"name": "open / close", "method": "toggle", "of": "windows"},
		"open": {"name": "open", "method": "open", "of": "windows"},
		"close": {"name": "close", "method": "close", "of": "windows"},
		"show": {"name": "show", "method": "show", "of": "boxes"},
		"hide": {"name": "hide", "method": "hide", "of": "boxes"},
		"front": {"name": "bring to the front", "method": "move_to_front", "of": "both"},
		"add": {"name": "add 10", "method": "add", "give": "10", "of": "can"},
		"lower": {"name": "take 10 away", "method": "add", "give": "-10", "of": "can"},
	},
	"columns": [
		{"key": "method", "title": "Function", "type": "text", "start": "show"},
		{"key": "give", "title": "Given to it", "type": "text", "start": "", "tip": "10, true, \"text\"... Empty: nothing"},
		{"key": "of", "title": "For", "type": "choice", "start": "can", "options": {"windows": "Windows", "boxes": "Boxes that are no window", "both": "Windows and boxes", "can": "Every part that has this function"}},
	],
}

const SCENES := {
	"file": "kit_scenes", "title": "New scenes", "least": 1,
	"about": "What \"New interface scene\" can start with.",
	"first": {
		"empty": {"name": "Empty"},
		"menu": {"name": "Main menu", "about": "Main menu, settings and yes / no", "file": "res://ui/menu.tscn", "panels": ["main_menu", "settings", "confirm_window"]},
		"strategy": {"name": "Strategy game", "about": "Full strategy screen with the pause menu", "file": "res://ui/game_ui.tscn", "panels": ["strategy_screen", "event_window", "pause_menu"]},
		"rpg": {"name": "RPG", "about": "Full RPG screen with quests and the pause menu", "file": "res://ui/game_ui.tscn", "panels": ["rpg_screen", "quest_list", "pause_menu"]},
		"factory": {"name": "Factory", "about": "Full factory screen with the pause menu", "file": "res://ui/game_ui.tscn", "panels": ["factory_screen", "pause_menu"]},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
		{"key": "file", "title": "Saved as", "type": "text", "start": "res://ui/ui.tscn", "tip": "If it exists, a number is added"},
		{"key": "name_in", "title": "Name of the top node", "type": "text", "start": "UI"},
		{"key": "layer", "title": "In a CanvasLayer", "type": "flag", "start": false, "tip": "Stays in place when the camera moves, wherever the scene is put"},
		{"key": "back", "title": "Background", "type": "color", "start": Color(0, 0, 0, 0), "tip": "Transparent: none"},
		{"key": "panels", "title": "Panels in it", "type": "several", "start": [], "records": "kit_panels"},
		{"key": "closed", "title": "Windows wait closed", "type": "flag", "start": true, "tip": "Windows after the first panel are not seen when the game starts; a button or a key opens them"},
	],
}

const SCREENS := {
	"file": "kit_screens", "title": "Screens", "least": 1,
	"about": "Screens shown by \"Try screen sizes\". In a project in \"expand\" mode the area the game sees grows with the screen; the sizes are what the game sees, not the pixels of the device.",
	"first": {
		"wide": {"name": "Wide screen 16:9", "width": 1152, "height": 648},
		"ultrawide": {"name": "Ultrawide 21:9", "width": 1512, "height": 648},
		"old": {"name": "Old screen 4:3", "width": 1152, "height": 864},
		"phone": {"name": "Vertical phone", "width": 1152, "height": 2048},
	},
	"columns": [
		{"key": "width", "title": "Width", "type": "number", "start": 1152, "low": 100, "high": 8000, "step": 1},
		{"key": "height", "title": "Height", "type": "number", "start": 648, "low": 100, "high": 8000, "step": 1},
		{"key": "edge", "title": "Keep free at the edges", "type": "number", "start": 0, "low": 0, "high": 500, "step": 1, "tip": "Notch of a phone, edges of a television: parts in this strip are listed too"},
		{"key": "back", "title": "Color behind it", "type": "color", "start": BACK},
		{"key": "off", "title": "Leave out", "type": "flag", "start": false},
	],
}

const ICON_FOLDERS := {
	"file": "kit_icon_folders", "title": "Icon folders",
	"about": "Folders whose pictures the Icon tab shows. Copy an icon pack into the project and add its folder here.",
	"first": {
		"mine": {"name": "My pictures", "folder": "res://ui/pictures/", "pixel": true},
		"kit": {"name": "Icons of the kit", "folder": P},
	},
	"columns": [
		{"key": "folder", "title": "Folder", "type": "folder", "start": ""},
		{"key": "deep", "title": "Folders in it too", "type": "flag", "start": false},
		{"key": "pixel", "title": "Sharp pixels", "type": "flag", "start": false, "tip": "PNG files are not smoothed when they are enlarged"},
		{"key": "side", "title": "Size of the tiles", "type": "number", "start": 40, "low": 20, "high": 200, "step": 2},
	],
}

const PALETTES := {
	"file": "kit_palettes", "title": "Palettes", "least": 1,
	"about": "Colors offered in the drawing window.",
	"first": {
		"kit": {"name": "Colors", "colors": [
			Color("#1a1c2c"), Color("#5d275d"), Color("#b13e53"), Color("#ef7d57"), Color("#ffcd75"), Color("#a7f070"), Color("#38b764"), Color("#257179"),
			Color("#29366f"), Color("#3b5dc9"), Color("#41a6f6"), Color("#73eff7"), Color("#f4f4f4"), Color("#94b0c2"), Color("#566c86"), Color("#333c57"),
			Color("#000000"), Color("#ffffff"), Color("#6e2727"), Color("#8b5a2b"), Color("#c28a4f"), Color("#e8c170"), Color("#4a4a4a"), Color("#b8b8b8")]},
	},
	"columns": [
		{"key": "colors", "title": "Colors", "type": "colors", "start": []},
	],
}

const CANVASES := {
	"file": "kit_canvases", "title": "Drawing sizes", "least": 1,
	"about": "Sizes a pixel drawing can have.",
	"first": {
		"icon_16": {"name": "16 × 16", "width": 16, "height": 16, "start": "icon"},
		"icon_24": {"name": "24 × 24", "width": 24, "height": 24},
		"icon_32": {"name": "32 × 32", "width": 32, "height": 32},
		"icon_48": {"name": "48 × 48", "width": 48, "height": 48},
		"icon_64": {"name": "64 × 64", "width": 64, "height": 64},
		"frame_12": {"name": "12 × 12", "width": 12, "height": 12, "start": "frame"},
		"frame_9": {"name": "9 × 9", "width": 9, "height": 9},
		"wide_32": {"name": "32 × 16", "width": 32, "height": 16},
	},
	"columns": [
		{"key": "width", "title": "Width", "type": "number", "start": 16, "low": 1, "high": 128, "step": 1},
		{"key": "height", "title": "Height", "type": "number", "start": 16, "low": 1, "high": 128, "step": 1},
		{"key": "start", "title": "New drawings start with it", "type": "choice", "start": "", "options": {"": "no", "icon": "Icons", "frame": "Frames"}},
	],
}


# --- Tabs, groups and parts -----------------------------------------------------


static func groups_in(tab: String) -> Array:
	return MadeLists.records(GROUPS).keys().filter(func(key: String) -> bool: return MadeLists.value(GROUPS, key, "tab") == tab)


static func parts_in(group: String) -> Array:
	return MadeLists.records(PARTS).keys().filter(func(key: String) -> bool: return MadeLists.value(PARTS, key, "group") == group)


## The list a key belongs to; empty if there is no such part or panel.
static func list_of(key: String) -> Dictionary:
	return PARTS if MadeLists.has(PARTS, key) else (PANELS if MadeLists.has(PANELS, key) else {})


## Values of a folder: [["Gold", 250], ...]
static func values_of(folder: String) -> Array:
	var result := []
	for line: String in str(MadeLists.value(FOLDERS, folder, "values")).split("\n", false):
		var cut := line.find("=")
		var title := line.left(cut).strip_edges() if cut >= 0 else line.strip_edges()
		if title.is_empty():
			continue
		var start: Variant = str_to_var(line.substr(cut + 1).strip_edges()) if cut >= 0 else 0
		result.append([title, start if start != null else line.substr(cut + 1).strip_edges()])
	return result


# --- Events -----------------------------------------------------------------------


## Keys of the events that fit the node, the most used one first.
static func events_of(node: Node) -> Array:
	return MadeLists.records(EVENTS).keys().filter(func(key: String) -> bool:
		if not node.has_signal(MadeLists.value(EVENTS, key, "signal")):
			return false
		if MadeLists.value(EVENTS, key, "own"):
			return node.get_script() != null and (node.get_script() as Script).has_script_signal(MadeLists.value(EVENTS, key, "signal"))
		for each: String in str(MadeLists.value(EVENTS, key, "node")).split(",", false):
			if node.is_class(each.strip_edges()):
				return true
		return false)


# --- On press -----------------------------------------------------------------------


static func is_window(node: Node) -> bool:
	return node.has_method("toggle")


## Keys of the actions that can be done to the node.
static func actions_for(node: Node) -> Array:
	return MadeLists.records(ACTIONS).keys().filter(func(key: String) -> bool:
		if not node.has_method(MadeLists.value(ACTIONS, key, "method")):
			return false
		match MadeLists.value(ACTIONS, key, "of"):
			"windows":
				return is_window(node)
			"boxes":
				return _is_box(node) and not is_window(node)
			"both":
				return is_window(node) or _is_box(node)
		# A function every node has (show, hide...) would make every node a target.
		return node.get_script() != null and (node.get_script() as Script).get_script_method_list().any(func(info: Dictionary) -> bool: return info["name"] == MadeLists.value(ACTIONS, key, "method")))


static func _is_box(node: Node) -> bool:
	return node is PanelContainer and not node.get_parent() is Container


static func action_call(target: Object, key: String) -> Callable:
	var given := str(MadeLists.value(ACTIONS, key, "give")).strip_edges()
	var call := Callable(target, MadeLists.value(ACTIONS, key, "method"))
	return call.bind(str_to_var(given)) if given else call


## The action a connection was made with; "" if it is none of the list.
static func action_of(call: Callable) -> String:
	for key: String in MadeLists.records(ACTIONS):
		if MadeLists.value(ACTIONS, key, "method") == str(call.get_method()):
			var given := str(MadeLists.value(ACTIONS, key, "give")).strip_edges()
			if call.get_bound_arguments() == ([str_to_var(given)] if given else []):
				return key
	return ""
