@tool
extends VBoxContainer
## All moves there are: ready-made ones for every kind of weapon, the ones that were kept (res://moves/), and those
## of the other weapons. Clicking one shows it; then it can be added, put in place of another one or used as the
## charged move. The Moves tab opens it.

signal closed
## They are copies already.
signal taken(moves: Array[WeaponMove], charged: WeaponMove, how: How)

const Drawer = preload("weapon_drawer.gd")
const Recipes = preload("weapon_recipes.gd")
const Lists = preload("weapon_lists.gd")
const View = preload("move_view.gd")
const FOLDER := "res://moves/"

enum How { ADD, REPLACE_ONE, AS_CHARGED, REPLACE_ALL }

## The Items screen.
var screen: Control
## Name of the move that is chosen in the Moves tab; "" for none.
var instead_of := ""

var _view: View
var _facts: Label
var _buttons: HFlowContainer
var _list: VBoxContainer
var _search: LineEdit
## What is shown: one move, or all of a weapon.
var _moves: Array[WeaponMove] = []
var _charged: WeaponMove
var _is_whole := false
## Set for a move that was kept: its file.
var _file := ""
var _pressed: Button
var _faces := {}


func build(owner_screen: Control) -> void:
	screen = owner_screen
	var unit: float = screen.unit
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	add_child(top)
	screen.button(top, "◀ Back", func() -> void: closed.emit())
	_search = LineEdit.new()
	_search.placeholder_text = "Search moves and weapons"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _fill())
	top.add_child(_search)
	_view = View.new()
	_view.unit = unit
	_view.can_change = false
	_view.custom_minimum_size.y = 130 * unit
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_stretch_ratio = 0.8
	add_child(_view)
	_facts = screen.label(self, "", "dim")
	_buttons = screen.flow(self)
	_list = screen.scroll_box(self)


func open(chosen_name: String) -> void:
	instead_of = chosen_name
	show()
	_pressed = null
	_moves.clear()
	_charged = null
	_fill()
	_show_chosen()


static func kept() -> Dictionary[String, WeaponMove]:
	var result: Dictionary[String, WeaponMove] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			var made := load(FOLDER + file) as WeaponMove if file.get_extension() == "tres" else null
			if made:
				result[FOLDER + file] = made
	return result


## Writes a copy of a move; returns the file.
static func keep(move: WeaponMove) -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var base := move.name.to_snake_case().validate_filename().replace(" ", "_")
	if base == "":
		base = "move"
	var file := FOLDER + base + ".tres"
	var number := 2
	while FileAccess.file_exists(file):
		file = "%s%s_%d.tres" % [FOLDER, base, number]
		number += 1
	var made := move.duplicate() as WeaponMove
	ResourceSaver.save(made, file)
	made.take_over_path(file)
	return file


# --- List ---------------------------------------------------------------------


func _fill() -> void:
	screen.clear(_list)
	var mine := kept()
	if mine:
		var row := _row("Kept", null)
		for file in mine:
			_choice(row, mine[file].name, _choose.bind([mine[file]], null, false, file), "Kept")
		_end(row)
	for item: GearItem in screen._items.values():
		if item == screen.def or item.moves.is_empty() and item.charged == null:
			continue
		_weapon(item.name, item.icon, Recipes.moves_of(item), item.charged)
	screen.label(_list, "Ready-made", "title")
	for kind: String in Recipes.kinds():
		if not _faces.has(kind):
			_faces[kind] = Drawer.texture(Drawer.icon(Recipes.face_of(kind)), 0.6 * screen.unit)
		var moves: Array[WeaponMove] = []
		for settings: Dictionary in Recipes.of(kind, "moves") + ([Recipes.of(kind, "last")] if Recipes.of(kind, "last") else []):
			moves.append(Recipes.ready_made(settings, Recipes.of(kind, "reach")))
		_weapon(MadeLists.title(Lists.KINDS, kind), _faces[kind], moves, null)
	var others := _row("Holding the button", null)
	for one: String in MadeLists.records(Lists.HOLDS):
		_choice(others, MadeLists.title(Lists.HOLDS, one), _choose.bind([Recipes.ready_made(MadeLists.value(Lists.HOLDS, one, "move"))], null, false, ""), "Holding the button")
	_end(others)


## A row of buttons with a name in front.
func _row(title: String, picture: Texture2D) -> HFlowContainer:
	var box: VBoxContainer = screen.card(_list)
	var row: HFlowContainer = screen.flow(box)
	if picture:
		var face := TextureRect.new()
		face.texture = picture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(22, 22) * screen.unit
		row.add_child(face)
	row.add_child(screen.caption(title))
	row.set_meta("bare", row.get_child_count())
	return row


## Empty rows go away again.
func _end(row: Control) -> void:
	if row.get_child_count() == int(row.get_meta("bare")):
		var panel := row.get_parent().get_parent()
		_list.remove_child(panel)
		panel.queue_free()


func _weapon(title: String, picture: Texture2D, moves: Array[WeaponMove], charged: WeaponMove) -> void:
	var row := _row(title, picture)
	for one in moves:
		_choice(row, one.name, _choose.bind([one], null, false, ""), title)
	if charged:
		_choice(row, "Hold: " + charged.name, _choose.bind([charged], null, false, ""), title)
	if moves.size() + (1 if charged else 0) > 1:
		_choice(row, "All of them", _choose.bind(moves, charged, true, ""), title)
	_end(row)


func _choice(row: Control, text: String, take: Callable, group: String) -> void:
	var wanted := _search.text.strip_edges().to_lower()
	if wanted and not text.to_lower().contains(wanted) and not group.to_lower().contains(wanted):
		return
	var made := Button.new()
	made.text = text
	made.toggle_mode = true
	made.pressed.connect(func() -> void:
		if is_instance_valid(_pressed):
			_pressed.set_pressed_no_signal(false)
		_pressed = made
		made.set_pressed_no_signal(true)
		take.call())
	row.add_child(made)


# --- The chosen one -----------------------------------------------------------


func _choose(moves: Array, charged: WeaponMove, is_whole: bool, file: String) -> void:
	_moves.assign(moves)
	_charged = charged
	_is_whole = is_whole
	_file = file
	_show_chosen()


func _show_chosen() -> void:
	screen.clear(_buttons)
	_view.visible = not _moves.is_empty()
	if _moves.is_empty():
		_facts.text = "Click a move to see it."
		return
	var with: Dictionary = screen.numbers_with_item()
	var kit := with["kit"] as GearKit
	kit.moves = _moves.duplicate()
	kit.charged = _charged
	_view.with = with
	_view.only = null if _is_whole else _moves[0]
	_view.foe = screen.somebody()
	_view.start()
	_facts.text = _words(with)
	if _is_whole:
		screen.button(_buttons, "Take all of them", _take.bind(How.REPLACE_ALL), "In place of the moves it has now")
		screen.button(_buttons, "Add all of them", _take.bind(How.ADD))
		return
	screen.button(_buttons, "Add it", _take.bind(How.ADD), "As the last move of the round")
	if instead_of:
		screen.button(_buttons, "In place of %s" % instead_of, _take.bind(How.REPLACE_ONE))
	screen.button(_buttons, "For holding the button", _take.bind(How.AS_CHARGED))
	if _file:
		screen.button(_buttons, "Forget it", _forget, "The file goes to the recycle bin; weapons that have this move keep theirs")


func _words(with: Dictionary) -> String:
	if _is_whole:
		var whole := GearRules.round_of(with)
		return "One round with this weapon: %d hits, %s damage in %.2f s." % [whole["hits"], ValueList.short(snappedf(whole["damage"], 0.1)), whole["seconds"]]
	var one := _moves[0]
	var parts := PackedStringArray(["%s × damage" % ValueList.short(snappedf(one.damage, 0.01))])
	if one.kind == WeaponMove.Kind.SHOT:
		if one.shots > 1:
			parts[0] = "%d shots, each %s" % [one.shots, parts[0]]
		if one.pierces:
			parts.append("goes through %d" % one.pierces)
		if one.blast > 0.0:
			parts.append("explodes")
		if one.turns > 0.0:
			parts.append("turns to them")
	if not is_equal_approx(one.push, 1.0):
		parts.append("pushes × %s" % ValueList.short(one.push))
	if one.lunge:
		parts.append("%d px %s" % [absi(roundi(one.lunge)), "forward" if one.lunge > 0.0 else "back"])
	if one.effect:
		parts.append(one.effect)
	return "%s: %s." % [one.name, ", ".join(parts)]


func _take(how: How) -> void:
	var copies: Array[WeaponMove] = []
	for one in _moves:
		copies.append(one.duplicate() as WeaponMove)
	taken.emit(copies, _charged.duplicate() as WeaponMove if _charged else null, how)


func _forget() -> void:
	OS.move_to_trash(ProjectSettings.globalize_path(_file))
	screen.scan()
	_moves.clear()
	_fill()
	_show_chosen()
