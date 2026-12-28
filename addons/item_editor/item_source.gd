@tool
extends "res://addons/battle_rows/enemy_source.gd"
## What "Definitions..." of the Items screen shows: every list behind items, weapons and their pictures, the rows of the
## forms, the numbers of the player and the bag, and ready-made packs.

const Lists = preload("weapon_lists.gd")
const Others = preload("other_lists.gd")
const Packs = preload("item_starters.gd")
const Drawer = preload("weapon_drawer.gd")
const ThingWindow = preload("res://addons/battle_rows/thing_window.gd")
const MoveRows = preload("res://addons/battle_rows/move_rows.gd")
const MoveView = preload("move_view.gd")
const Shapes = preload("res://addons/ui_kit/icon_shapes.gd")

## func(key of a part): opens the page Shapes; set by the screen.
static var open_shape := Callable()

## The weapon kind whose heads are listed.
var _kind := ""


func editor() -> String:
	return "Items"


func lists() -> Array[Dictionary]:
	return [ItemLists.PLACES, ItemLists.KINDS, ItemLists.RARITIES, ItemLists.VALUES,
		Lists.KINDS, Lists.HOLDS, Lists.EXTRAS, Others.STARTS, Lists.MATERIALS, Lists.COLORS, Lists.FAMILIES, Lists.PARTS, Lists.WORDS, Lists.RULES,
		Lists.MOVE_STARTS, Lists.COMBO_STARTS, Lists.EFFECT_STARTS, Lists.LEVEL_PLANS, Lists.ROLL_STARTS, Lists.PRICE_STEPS,
		BattleLists.DAMAGE, BattleLists.MOMENTS, BattleLists.ACTIONS, BattleLists.TARGETS, BattleLists.POWER_STARTS,
		ItemLists.BAG_ROWS, ItemLists.BAG_WORDS, ValueLists.COMPARES, ValueLists.ACTIONS, ValueLists.PLACES, ItemLists.CHECKS]


func forms() -> Dictionary:
	return {
		"GearItem": {"title": "Items", "rows": {"price": "Price", "text": "What the player reads", "changes": "What it changes", "needs": "Only if", "deeper": "What else it has", "hand": "In the hand"}},
		"EffectDef": {"title": "Effects", "rows": {"text": "Note", "seconds": "Lasts", "most": "Adds up to", "again": "Again and again", "meanwhile": "As long as it lasts", "becomes": "Turns into"}},
		"ItemSet": {"title": "Sets", "rows": {"steps": "Bonuses"}},
		"FightPower": {"title": "Powers", "rows": {}},
	}


func numbers() -> PackedStringArray:
	return ["max_health", "armor", "walk_speed", "sword_damage", "sword_reach", "sword_angle", "sword_time", "sword_rest", "sword_push", "critical_chance", "critical_damage",
		"dodge_rest", "block_chance", "bag_keys", "bag_quick_key", "bag_columns", "bag_slot_size", "bag_better_color", "bag_worse_color", "bag_power_color"]


func templates() -> Array[Dictionary]:
	return Packs.all()


func things_for(column: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if column.get("part", "") == "head" and _kind:
		# Only the heads of its family, and what is ticked already.
		var family: String = MadeLists.value(Lists.KINDS, _kind, "family")
		var ticked: Array = MadeLists.value(Lists.KINDS, _kind, "heads")
		return super(column).filter(func(one: Dictionary) -> bool: return one["key"] in ticked or MadeLists.value(Lists.PARTS, one["key"], "family") == family)
	if column.has("sorts"):
		for list: Dictionary in [ItemLists.PLACES, ItemLists.KINDS]:
			for key: String in MadeLists.records(list):
				var is_place: bool = list["file"] == ItemLists.PLACES["file"]
				result.append({"key": ("worn:" if is_place else "kind:") + key, "title": MadeLists.title(list, key) + (" (worn)" if is_place else ""), "group": "", "icon": null})
		return result
	if column.has("icon_shapes"):
		for key: String in Shapes.keys():
			result.append({"key": key, "title": Shapes.title(key), "group": "", "icon": null})
		return result
	return super(column)


# --- Boxes for moves, powers, items and shapes --------------------------------


func box(column: Dictionary, now: Variant, put: Callable, window: Window) -> Control:
	_kind = window._selected if column.get("part", "") == "head" and MadeLists.has(Lists.KINDS, window._selected) else ""
	match column["type"]:
		"move":
			var row := HFlowContainer.new()
			var settings: Dictionary = now if now is Dictionary else {}
			if settings.is_empty() and column.has("none"):
				_note(row, column["none"])
			_button(row, "Change..." if settings else "Choose..." if column.has("none") else "Change...", func() -> void: _edit_move(settings, window, func(to: Dictionary) -> void: _give(put, to, window)))
			if settings:
				_note(row, move_words(settings))
				if column.has("none"):
					_button(row, "×", func() -> void: _give(put, {}, window)).tooltip_text = column["none"]
			return row
		"moves":
			return _moves_box(now if now is Array else [], put, window)
		"power":
			var settings: Dictionary = now if now is Dictionary else {}
			var row := HFlowContainer.new()
			_button(row, "Change...", func() -> void: _edit_power(settings, window, func(to: Dictionary) -> void: _give(put, to, window)))
			_note(row, (Others.unpack(FightPower.new(), settings) as FightPower).words("you"))
			return row
		"item":
			var settings: Dictionary = now if now is Dictionary else {}
			var column_box := VBoxContainer.new()
			_button(column_box, "Change...", func() -> void: _edit_item(settings, window, func(to: Dictionary) -> void: _give(put, to, window))).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			for one: String in load("res://addons/item_editor/item_maker.gd").what_it_does(Others.unpack(GearItem.new(), settings)):
				_note(column_box, "• " + one)
			return column_box
		"shape":
			var row := HBoxContainer.new()
			var key: String = window._selected
			if MadeLists.has(Lists.PARTS, key):
				var face := TextureRect.new()
				var layer: String = MadeLists.value(Lists.PARTS, key, "layer")
				var look := {"family": "Blade", "long": 1.0, "mark": "mark_none", layer: key}
				if layer == "head":
					look["family"] = MadeLists.value(Lists.PARTS, key, "family")
				face.texture = Drawer.texture(Drawer.icon(look), 1.0)
				row.add_child(face)
			_button(row, "Draw it...", func() -> void:
				if open_shape.is_valid():
					window.hide()
					open_shape.call(key))
			return row
	return super(column, now, put, window)


## The new value, and the record shows itself again.
static func _give(put: Callable, to: Variant, window: Window) -> void:
	put.call(to)
	window._build_form.call_deferred()


static func _button(parent: Control, text: String, pressed: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.pressed.connect(pressed)
	parent.add_child(made)
	return made


static func _note(parent: Control, text: String) -> void:
	var made := Label.new()
	made.text = text
	made.modulate = Color(1, 1, 1, 0.7)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = 260
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(made)


## "Slash: swing, × 1.2 damage"
static func move_words(settings: Dictionary) -> String:
	var move := Lists.move_from(settings)
	var words := PackedStringArray(["%s: %s" % [move.name, str(WeaponMove.KIND_NAMES[move.kind]).to_lower()], "× %s damage" % ValueList.short(move.damage)])
	if move.kind == WeaponMove.Kind.SHOT and move.shots > 1:
		words.append("%d shots" % move.shots)
	if not is_equal_approx(move.reach, 1.0):
		words.append("× %s reach" % ValueList.short(move.reach))
	return ", ".join(words)


func _moves_box(now: Array, put: Callable, window: Window) -> Control:
	var all := VBoxContainer.new()
	for i in now.size():
		var row := HBoxContainer.new()
		all.add_child(row)
		_button(row, "%d  %s" % [i + 1, now[i].get("name", "Move")], func() -> void: _edit_move(now[i], window, func(to: Dictionary) -> void:
			var changed := now.duplicate()
			changed[i] = to
			_give(put, changed, window))).tooltip_text = "Click to change it"
		_note(row, move_words(now[i]))
		if i > 0:
			_button(row, "▲", func() -> void:
				var changed := now.duplicate()
				changed.remove_at(i)
				changed.insert(i - 1, now[i])
				_give(put, changed, window))
		_button(row, "×", func() -> void:
			var changed := now.duplicate()
			changed.remove_at(i)
			_give(put, changed, window))
	var add := MenuButton.new()
	add.text = "+ Move ▾"
	add.flat = false
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var starts := MadeLists.records(Lists.MOVE_STARTS).keys()
	for key: String in starts:
		add.get_popup().add_item(MadeLists.title(Lists.MOVE_STARTS, key))
	add.get_popup().index_pressed.connect(func(at: int) -> void:
		var made: Dictionary = {"name": MadeLists.title(Lists.MOVE_STARTS, starts[at])}.merged(MadeLists.value(Lists.MOVE_STARTS, starts[at], "move"), true)
		_give(put, now + [made], window))
	all.add_child(add)
	return all


func _edit_move(settings: Dictionary, window: Window, taken: Callable) -> void:
	var move := Lists.move_from(settings)
	var rows := func(screen: Control, parent: Control) -> void:
		var one: WeaponMove = screen.def
		if screen.top.get_child_count() == 0:
			var made := MoveView.new()
			made.unit = screen.unit
			made.can_change = false
			made.custom_minimum_size = Vector2(300, 150) * screen.unit
			screen.top.add_child(made)
		var view: MoveView = screen.top.get_child(0)
		view.with = GearRules.numbers(screen.plain_numbers, [])
		view.only = one
		view.foe = EnemyDef.all().values()[0] if EnemyDef.all() else null
		view.start()
		var top: HFlowContainer = screen.flow(parent)
		var title: LineEdit = screen.line(one, "name", "Name of the move")
		title.custom_minimum_size.x = 130 * screen.unit
		top.add_child(title)
		top.add_child(screen.choice(one, "kind", WeaponMove.KIND_NAMES, true))
		MoveRows.fill(screen, parent, one)
	var made := ThingWindow.open(window, "Move", move, rows, func(to: WeaponMove) -> void: taken.call(Lists.settings_of(to)), Vector2(660, 640))
	for child in made.get_children():
		if child is ThingWindow:
			child.fresh_numbers = func(screen: Control) -> void: screen.top.get_child(0).start()


func _edit_power(settings: Dictionary, window: Window, taken: Callable) -> void:
	var power := Others.unpack(FightPower.new(), settings) as FightPower
	var rows := func(screen: Control, parent: Control) -> void:
		var only: Array[Resource] = [screen.def]
		screen._power_card(parent, only, screen.def, BattleLists.offered(BattleLists.MOMENTS, "items"), false)
	ThingWindow.open(window, "Power", power, rows, func(to: FightPower) -> void: taken.call(Others.pack(to)), Vector2(620, 340))


func _edit_item(settings: Dictionary, window: Window, taken: Callable) -> void:
	var item := Others.unpack(GearItem.new(), settings) as GearItem
	var rows := func(screen: Control, parent: Control) -> void:
		var one: GearItem = screen.def
		screen.label(parent, "What it changes", "title")
		parent.add_child(screen.number(one, "seconds", 0, 600, 0.5, "Lasts", "s (only for things that are used; 0 = for good)", 60))
		screen.changes_box(parent, one.changes, "+ Change")
		screen.label(parent, "What happens", "title")
		screen.powers_box(parent, one.powers, [FightPower.When.USED] + BattleLists.offered(BattleLists.MOMENTS, "items"), false)
		screen.label(parent, "Less damage of a kind", "title")
		screen.shares_box(parent, one, "resists", 0.0, 1.0)
		screen.label(parent, "Whoever wears it is never", "title")
		screen.immune_box(parent, one)
	ThingWindow.open(window, "What it does", item, rows, func(to: GearItem) -> void: taken.call(Others.pack(to)), Vector2(640, 600))
