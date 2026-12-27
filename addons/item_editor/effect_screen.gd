@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The "Effects" tab: burning, poison, frozen... On the left what it does, on the right how it looks and works,
## what it means for each enemy, and who gives it. Every effect is one file in res://effects/.

const View = preload("effect_view.gd")
## What a new one begins with.
const NEW_EFFECTS := {
	"Damage again and again": {"damage": 1, "every": 1.0, "seconds": 4.0, "color": Color("#ff8a3c")},
	"Slower": {"walk": 0.6, "tempo": 0.8, "color": Color("#a9e4ff")},
	"Cannot move": {"stops": true, "seconds": 1.2, "color": Color("#ffe45c")},
	"Takes more damage": {"takes": 1.3, "color": Color("#c58af0")},
	"Does less damage": {"does": 0.7, "color": Color("#9aa3b8")},
	"Healing": {"damage": -1, "every": 1.0, "seconds": 4.0, "color": Color("#8fe07a")},
	"Faster": {"walk": 1.35, "color": Color("#8fe07a")},
	"Stronger": {"does": 1.5, "color": Color("#ff8a80")},
}

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _new_kind: OptionButton
var _view: View
var _times: SpinBox
var _words: Label
var _table: GridContainer
var _given: Label
var _warnings: VBoxContainer
var _enemies: Dictionary[String, EnemyDef] = {}


func folder() -> String:
	return EffectDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EffectDef


func make_new(title: String) -> Resource:
	var made := EffectDef.new()
	made.name = title
	var settings: Dictionary = NEW_EFFECTS.values()[maxi(_new_kind.selected, 0)]
	for key: String in settings:
		made.set(key, settings[key])
	return made


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 280 * unit
	split.add_child(left)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New effect"
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	left.add_child(_new_name)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_kind = options(NEW_EFFECTS.keys(), 0, func(_at: int) -> void: pass)
	_new_kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_new_kind)
	button(row, "Add", _create_typed)
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_list = scroll_box(halves)
	_list.add_theme_constant_override("separation", roundi(2 * unit))
	_form = scroll_box(halves)
	_list.get_parent().size_flags_stretch_ratio = 0.45
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	row = HBoxContainer.new()
	right.add_child(row)
	row.add_child(caption("Given"))
	_times = number_box(1, 1, 20, 1, func(_to: float) -> void: _show())
	row.add_child(_times)
	row.add_child(caption("times"))
	_view = View.new()
	_view.unit = unit
	_view.custom_minimum_size = Vector2(300, 190) * unit
	right.add_child(_view)
	_words = label(right, "")
	var below := scroll_box(right)
	label(below, "What it means for them", "title")
	_table = GridContainer.new()
	_table.columns = 4
	_table.add_theme_constant_override("h_separation", roundi(18 * unit))
	below.add_child(_table)
	label(below, "Who gives it", "title")
	_given = label(below, "")
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	right.add_child(_warnings)


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	read_plain()
	_enemies = EnemyDef.all()
	if def == null and not keys().is_empty():
		def = read(keys()[0])
	_fill_list()
	_build_form()
	_show()


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_build_form.call_deferred()
	_show()


func _fill_list() -> void:
	clear(_list)
	for key in keys():
		var one: EffectDef = read(key)
		var item := button(_list, one.name, select.bind(key))
		item.icon = one.icon if one.icon else dot(one.color)
		item.add_theme_constant_override("icon_max_width", roundi(22 * unit))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = one == def
		plain_icon(item)


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first effect above.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(picture_slot("icon", 72.0))
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(beside)
	beside.add_child(line(def, "name", "Name"))
	var color := ColorPickerButton.new()
	color.color = def.color
	color.custom_minimum_size.y = 26 * unit
	color.tooltip_text = "Color of whoever has it, and of its dots"
	color.edit_alpha = false
	color.pressed.connect(remember)
	color.color_changed.connect(func(to: Color) -> void:
		def.color = to
		changed())
	beside.add_child(color)
	_form.add_child(area(def, "text", "Note", 34))
	number_row(_form, def, "seconds", 0.1, 600, 0.1, "Lasts", "s")
	number_row(_form, def, "most", 1, 50, 1, "Adds up to", "×", "Given again while it is there, it gets stronger, up to this many times. The time begins anew.", true)
	var box := section(_form, "Again and again")
	number_row(box, def, "damage", -1000, 1000, 1, "Damage", "", "Less than 0 heals. Armor does not help against it.")
	number_row(box, def, "every", 0.1, 60, 0.1, "every", "s")
	choice_row(box, "Kind", kind_picker(def, "kind"))
	number_row(box, def, "spreads", 0, 500, 1, "Jumps over", "px", "Enemies this close to one who has it get it, too. 0: it stays with one.")
	box = section(_form, "As long as it lasts")
	percent_row(box, def, "walk", "Walks at", "% speed", "", 110, 500)
	percent_row(box, def, "tempo", "Attacks at", "% speed", "Only for enemies", 110, 500)
	percent_row(box, def, "takes", "Takes", "% damage", "", 110, 1000)
	percent_row(box, def, "does", "Does", "% damage", "", 110, 1000)
	tick(box, def, "stops", "Cannot do anything")
	box = section(_form, "Turns into", def.becomes != "")
	choice_row(box, "Full: becomes", effect_picker(def, "becomes", "Nothing"), "Once it is there as often as it can be, it goes and this one comes")


func _show() -> void:
	clear(_warnings)
	clear(_table)
	_given.text = ""
	_words.text = ""
	_view.effect = def
	if def:
		_words.text = def.name + ": " + def.words() + "."
		for problem: String in def.problems():
			label(_warnings, "⚠ " + problem, "warning")
		_fill_table()
		var where := givers(def.id())
		_given.text = ", ".join(where) if where else "Nobody yet. Weapons give it in Items > Moves, items in Items > Powers, enemies in the Enemies screen."
	_view.numbers = plain_numbers
	_view.foe = _enemies.values()[0] if _enemies else null
	_view.times = int(_times.value)
	_view.start()


## All of its damage, with the weak spots of each enemy.
func _fill_table() -> void:
	for title: String in ["", "All its damage", "Of its health", "Speed"]:
		var head := caption(title)
		head.modulate = Color(1, 1, 1, 0.65)
		_table.add_child(head)
	var count := mini(int(_times.value), def.most)
	var rows: Array[Array] = [["The player", int(plain_numbers.get("max_health", 1)), 1.0, float(plain_numbers.get("walk_speed", 0)), false]]
	for key in _enemies:
		var foe := _enemies[key]
		rows.append([foe.name, foe.health, foe.takes_of(def.kind), foe.speed, foe.immune.has(def.id())])
	for row in rows:
		_table.add_child(caption(row[0]))
		if row[4]:
			_table.add_child(caption("cannot get it"))
			_table.add_child(caption(""))
			_table.add_child(caption(""))
			continue
		var each: float = def.damage * row[2]
		if def.damage > 0 and row[2] > 0.0:
			each = maxf(roundf(each), 1.0)
		var whole: float = each * floori(def.seconds / maxf(def.every, 0.1) + 0.001) * count
		_table.add_child(caption("+%d" % -whole if whole < 0 else str(roundi(whole)) if whole else "–"))
		var part := caption("%d%%" % roundi(absf(whole) / maxf(row[1], 1.0) * 100.0) if whole else "")
		if whole >= row[1]:
			part.text += "  (kills it)"
			part.add_theme_color_override("font_color", Color("#ff8a80"))
		_table.add_child(part)
		_table.add_child(caption("stands still" if def.stops else "%d → %d" % [roundi(row[3]), roundi(row[3] * pow(def.walk, count))] if def.walk != 1.0 else ""))


## Everybody and everything that gives an effect: names.
static func givers(key: String) -> PackedStringArray:
	var result := PackedStringArray()
	var add := func(what: String) -> void:
		if not result.has(what):
			result.append(what)
	var items := GearItem.everything()
	for one in items:
		var item := items[one]
		for move: WeaponMove in item.moves + [item.charged]:
			if move and move.effect == key:
				add.call("%s (%s)" % [item.name, move.name])
		if item.powers.any(func(power: FightPower) -> bool: return power and power.effect == key):
			add.call(item.name)
	var sets := ItemSet.all()
	for one in sets:
		for step: SetStep in sets[one].steps:
			if step and step.powers.any(func(power: FightPower) -> bool: return power and power.effect == key):
				add.call("the set " + sets[one].name)
	var enemies := EnemyDef.all()
	for one in enemies:
		var foe := enemies[one]
		for attack: EnemyAttack in foe.attacks:
			if attack and attack.effect == key:
				add.call("%s (%s)" % [foe.name, attack.name])
		if foe.touch_effect == key:
			add.call("touching %s" % foe.name)
		if foe.all_powers().any(func(power: FightPower) -> bool: return power.effect == key):
			add.call(foe.name)
	var effects := EffectDef.all()
	for one in effects:
		if effects[one].becomes == key:
			add.call("%s, once it is there %d times" % [effects[one].name, effects[one].most])
	return result


func _delete_note(key: String) -> String:
	var where := givers(key)
	return "These give it: %s." % ", ".join(where) if where else ""
