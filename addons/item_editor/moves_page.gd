@tool
extends VBoxContainer
## The "Moves" tab of the Items screen: the strikes of a weapon, their times on a bar, their shape on the ground,
## and what comes after holding the button.

const View = preload("move_view.gd")
const Bar = preload("combo_bar.gd")
const Library = preload("move_library.gd")
## The whole round, and the charged move, in place of the number of a move.
const ALL := -1
const CHARGED := -2
const SWING := WeaponMove.Kind.SWING
const STAB := WeaponMove.Kind.STAB
const SPIN := WeaponMove.Kind.SPIN
const SHOT := WeaponMove.Kind.SHOT
## Ready-made rows of moves to begin with; everything can be changed afterwards.
const WEAPONS := {
	"Sword: two slashes, one thrust": [
		{"name": "Slash"},
		{"name": "Back slash", "back": true},
		{"name": "Thrust", "kind": STAB, "damage": 1.5, "reach": 1.3, "wide": 22.0, "lunge": 26.0, "rest": 1.6}],
	"Dagger: quick stabs": [
		{"name": "Stab", "kind": STAB, "time": 0.8, "rest": 0.5, "damage": 0.7, "reach": 0.8, "wide": 24.0, "lunge": 10.0},
		{"name": "Stab again", "kind": STAB, "time": 0.8, "rest": 0.5, "damage": 0.7, "reach": 0.8, "wide": 24.0, "lunge": 10.0},
		{"name": "Slit", "damage": 1.2, "angle": 0.9, "reach": 0.85, "lunge": 18.0, "rest": 1.6, "back": true}],
	"Spear: far and narrow": [
		{"name": "Thrust", "kind": STAB, "reach": 1.6, "wide": 16.0},
		{"name": "Thrust again", "kind": STAB, "reach": 1.6, "wide": 16.0},
		{"name": "Sweep", "angle": 2.2, "reach": 1.3, "damage": 0.75, "push": 1.8, "rest": 1.5}],
	"Hammer: slow and heavy": [
		{"name": "Heavy swing", "ready": 0.25, "damage": 1.8, "push": 2.0, "time": 1.4, "rest": 1.8},
		{"name": "Slam", "kind": SPIN, "ready": 0.4, "damage": 2.4, "push": 2.5, "time": 1.4, "rest": 2.2}],
	"Bow: one arrow": [
		{"name": "Arrow", "kind": SHOT, "ready": 0.12, "shot_speed": 560.0, "shot_reach": 420.0, "rest": 1.8}],
	"Staff: shots that find their way": [
		{"name": "Bolt", "kind": SHOT, "shot_speed": 330.0, "shot_reach": 360.0, "shot_size": 9.0, "turns": 110.0, "rest": 2.0}],
	"Fan: three knives": [
		{"name": "Knives", "kind": SHOT, "shots": 3, "spread": 30.0, "damage": 0.6, "shot_reach": 240.0, "rest": 1.6}],
}
## Moves to add one by one.
const NEW_MOVES := {
	"Swing": {},
	"Back swing": {"back": true},
	"Stab": {"kind": STAB, "reach": 1.3, "wide": 20.0},
	"Lunge": {"kind": STAB, "reach": 1.2, "lunge": 60.0, "damage": 1.4, "ready": 0.08, "rest": 1.5},
	"Spin": {"kind": SPIN, "rest": 1.4},
	"Heavy swing": {"ready": 0.3, "damage": 2.0, "push": 2.0, "rest": 1.8},
	"Shot": {"kind": SHOT},
	"Ring of shots": {"kind": SHOT, "shots": 10, "spread": 360.0, "damage": 0.7, "shot_reach": 200.0},
	"Exploding shot": {"kind": SHOT, "blast": 60.0, "shot_speed": 300.0, "shot_size": 9.0, "rest": 2.0},
}

## The Items screen.
var screen: Control
var chosen := ALL
var view: View
var bar: Bar
var library: Library

var _row: HFlowContainer
var _form: VBoxContainer
var _facts: Label
var _none: Label
var _parts: VBoxContainer


func build(owner_screen: Control) -> void:
	screen = owner_screen
	name = "Moves"
	var unit: float = screen.unit
	_row = HFlowContainer.new()
	add_child(_row)
	_none = screen.label(self, "", "dim")
	_parts = VBoxContainer.new()
	_parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_parts)
	bar = Bar.new()
	bar.unit = unit
	bar.custom_minimum_size.y = 56 * unit
	bar.tooltip_text = "Yellow: draws back, red: strikes, blue: waits. Drag an edge to change a time. Click a move to choose it, drag it to another place."
	bar.picked.connect(pick)
	bar.move_started.connect(_remember)
	bar.time_changed.connect(func(number: int, key: String, to: float) -> void:
		bar.moves[number].set(key, to)
		screen.changed())
	bar.move_ended.connect(_done)
	bar.order_changed.connect(_reorder)
	_parts.add_child(bar)
	view = View.new()
	view.unit = unit
	view.custom_minimum_size = Vector2(190, 150) * unit
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.move_started.connect(_remember)
	view.shape_changed.connect(func(key: String, to: float) -> void:
		move().set(key, to)
		screen.changed())
	view.move_ended.connect(_done)
	_parts.add_child(view)
	_facts = screen.label(_parts, "", "dim")
	_form = screen.scroll_box(_parts)
	_form.get_parent().size_flags_stretch_ratio = 1.25
	library = Library.new()
	library.visible = false
	add_child(library)
	library.build(screen)
	library.closed.connect(close_library)
	library.taken.connect(_take_moves)


func open_library() -> void:
	library.open(move().name if move() and chosen >= 0 else "")
	show_item()


func close_library() -> void:
	library.hide()
	show_item()


func _take_moves(moves: Array[WeaponMove], charged: WeaponMove, how: Library.How) -> void:
	screen.remember()
	var of := item()
	match how:
		Library.How.ADD:
			of.moves.append_array(moves)
			if charged:
				of.charged = charged
			chosen = of.moves.size() - 1 if moves.size() == 1 else ALL
		Library.How.REPLACE_ONE:
			of.moves[chosen] = moves[0]
		Library.How.AS_CHARGED:
			of.charged = moves[0]
			chosen = CHARGED
		Library.How.REPLACE_ALL:
			of.moves.assign(moves)
			of.charged = charged
			chosen = ALL
	library.hide()
	screen.changed(true)


func _reorder(from: int, to: int) -> void:
	screen.remember()
	var list := item().moves
	var one := list[from]
	list.remove_at(from)
	list.insert(to, one)
	chosen = to
	screen.changed(true)


func _remember() -> void:
	screen.remember()


func _done() -> void:
	screen.changed(true)


func item() -> GearItem:
	return screen.def


## The move that is chosen; null for the whole round.
func move() -> WeaponMove:
	var of := item()
	if of == null or chosen == ALL:
		return null
	if chosen == CHARGED:
		return of.charged
	return of.moves[chosen] if chosen < of.moves.size() else null


func pick(number: int) -> void:
	chosen = number
	show_item.call_deferred()


## Everything again: another item, or rows were added or removed.
func show_item() -> void:
	screen.clear(_row)
	screen.clear(_form)
	var of := item()
	var can: bool = of != null and of.use == GearItem.Use.WORN and (of.slot == "Weapon" or of.held or of.moves or of.charged)
	if not can:
		library.hide()
	_row.visible = can and not library.visible
	_parts.visible = _row.visible and (not of.moves.is_empty() or of.charged != null)
	_none.visible = not _parts.visible and not library.visible
	_none.text = "Only weapons have moves." if not can else "It strikes with the usual swing of the player (sword_reach, sword_angle... in game/values.tscn). Choose what kind of weapon it is, or add moves one by one."
	if not can:
		return
	if move() == null:
		chosen = ALL
	if of.moves or of.charged:
		_choice("Whole round", ALL)
	for number in of.moves.size():
		if of.moves[number]:
			_choice("%d  %s" % [number + 1, of.moves[number].name], number)
	if of.charged:
		_choice("Hold: %s" % of.charged.name, CHARGED)
	_menu("+ Move", NEW_MOVES.keys(), add_move)
	if of.charged == null:
		_menu("+ Charged", NEW_MOVES.keys(), add_charged)
	_menu("Start from...", WEAPONS.keys(), start_from)
	screen.button(_row, "All moves...", open_library, "Ready-made moves, the ones you kept, and those of your other weapons, each of them moving")
	if chosen == ALL:
		_weapon_form(of)
	else:
		_move_form(of, move())
	show_numbers()


func _choice(text: String, number: int) -> void:
	var made: Button = screen.button(_row, text, pick.bind(number))
	made.toggle_mode = true
	made.button_pressed = chosen == number


func _menu(text: String, names: Array, take: Callable) -> void:
	var made := MenuButton.new()
	made.text = text
	made.flat = false
	for one: String in names:
		made.get_popup().add_item(one)
	made.get_popup().index_pressed.connect(func(at: int) -> void: take.call(names[at]))
	_row.add_child(made)


static func _made(title: String, settings: Dictionary) -> WeaponMove:
	var result := WeaponMove.new()
	result.name = title
	for key: String in settings:
		result.set(key, settings[key])
	return result


func add_move(kind: String) -> void:
	screen.remember()
	var of := item()
	# The usual swing stays the first one.
	if of.moves.is_empty() and of.charged == null and kind != "Swing":
		of.moves.append(_made("Swing", {}))
	of.moves.append(_made(kind, NEW_MOVES[kind]))
	chosen = of.moves.size() - 1
	screen.changed(true)


func add_charged(kind: String) -> void:
	screen.remember()
	item().charged = _made(kind, NEW_MOVES[kind])
	item().charged.damage *= 2.0
	chosen = CHARGED
	screen.changed(true)


func start_from(weapon: String) -> void:
	screen.remember()
	var of := item()
	of.moves.clear()
	for settings: Dictionary in WEAPONS[weapon]:
		of.moves.append(_made(settings["name"], settings))
	chosen = ALL
	screen.changed(true)


func _weapon_form(of: GearItem) -> void:
	var sides: HFlowContainer = screen.flow(_form)
	var box: VBoxContainer = screen.side_section(sides, "The weapon")
	screen.choice_row(box, "Damage", screen.kind_picker(of, "damage_kind"))
	if of.moves.size() > 1:
		screen.number_row(box, of, "combo_time", 0, 5, 0.05, "Next move if", "s", "The player has to strike again within this time; otherwise it begins with the first move")
	if of.charged:
		screen.number_row(box, of, "charge_time", 0.1, 5, 0.05, "Hold for", "s", "Then letting go brings the charged move")
	box = screen.side_section(sides, "Its numbers")
	screen.label(box, "Every number of a move is × the value of the player: sword_damage, sword_reach, sword_angle, sword_time, sword_rest, sword_push. So whatever changes those values changes all moves.", "dim")


func _move_form(of: GearItem, one: WeaponMove) -> void:
	var top: HFlowContainer = screen.flow(_form)
	var title: LineEdit = screen.line(one, "name", "Name of the move")
	title.custom_minimum_size.x = 130 * screen.unit
	top.add_child(title)
	top.add_child(screen.choice(one, "kind", WeaponMove.KIND_NAMES, true))
	if chosen >= 0:
		for way: int in [-1, 1]:
			var to: int = chosen + way
			var made: Button = screen.button(top, "◀" if way < 0 else "▶", _swap.bind(to), "Comes earlier" if way < 0 else "Comes later")
			made.disabled = to < 0 or to >= of.moves.size()
		screen.button(top, "Copy", _copy, "The same move once more, right after this one")
	screen.button(top, "Keep", _keep.bind(one), "Puts a copy among All moves, for other weapons")
	screen.button(top, "Remove", _remove)
	var sides: HFlowContainer = screen.flow(_form)
	var box: VBoxContainer = screen.side_section(sides, "Hit")
	screen.number_row(box, one, "damage", 0, 100, 0.05, "Damage", "×")
	screen.number_row(box, one, "push", 0, 100, 0.05, "Pushes back", "×")
	screen.choice_row(box, "Kind", screen.kind_picker(one, "damage_kind", "As the weapon"))
	screen.choice_row(box, "Gives", screen.effect_picker(one, "effect"))
	if one.effect:
		screen.percent_row(box, one, "effect_chance", "in")
	box = screen.side_section(sides, "Times")
	screen.number_row(box, one, "ready", 0, 5, 0.01, "Draws back", "s")
	screen.number_row(box, one, "time", 0.05, 20, 0.05, "Strikes", "×")
	screen.number_row(box, one, "rest", 0, 20, 0.05, "Waits", "×")
	if one.kind == SHOT:
		box = screen.side_section(sides, "Shot")
		screen.number_row(box, one, "shots", 1, 36, 1, "Shots", "", "", true)
		if one.shots > 1:
			screen.number_row(box, one, "spread", 0, 360, 5, "Spread", "°", "360: in all directions")
		screen.number_row(box, one, "shot_speed", 20, 3000, 10, "Speed", "px/s")
		screen.number_row(box, one, "shot_reach", 20, 4000, 10, "Flies", "px")
		screen.number_row(box, one, "shot_size", 2, 80, 1, "Half width", "px")
		screen.number_row(box, one, "pierces", 0, 50, 1, "Goes through", "enemies")
		screen.number_row(box, one, "bounces", 0, 50, 1, "Bounces off", "walls")
		screen.number_row(box, one, "turns", 0, 720, 10, "Turns to them", "°/s", "0: flies straight")
		screen.number_row(box, one, "blast", 0, 500, 5, "Explodes", "px", "Hurts everybody this close to where it ends")
		screen.picture_of(box, one, "shot_picture", "The shot")
	else:
		box = screen.side_section(sides, "Shape")
		screen.number_row(box, one, "reach", 0.1, 20, 0.05, "Reaches", "×")
		if one.kind == SWING:
			screen.number_row(box, one, "angle", 0.05, 10, 0.05, "Width", "×")
			screen.tick(box, one, "back", "From the other side")
		elif one.kind == STAB:
			screen.number_row(box, one, "wide", 2, 300, 1, "Width", "px")
	box = screen.side_section(sides, "The player", false)
	screen.number_row(box, one, "lunge", -300, 600, 1, "Steps forward", "px", "Less than 0: jumps back")
	screen.tick(box, one, "safe", "Nothing can hurt them meanwhile")


func _swap(to: int) -> void:
	screen.remember()
	var list := item().moves
	var other := list[to]
	list[to] = list[chosen]
	list[chosen] = other
	chosen = to
	screen.changed(true)


func _keep(one: WeaponMove) -> void:
	var file := Library.keep(one)
	screen.scan()
	_facts.text = "Kept as %s. It is in All moves now." % file


func _copy() -> void:
	screen.remember()
	item().moves.insert(chosen + 1, move().duplicate())
	chosen += 1
	screen.changed(true)


func _remove() -> void:
	screen.remember()
	if chosen == CHARGED:
		item().charged = null
	else:
		item().moves.remove_at(chosen)
	chosen = ALL
	screen.changed(true)


## After a number was changed; the rows stay.
func show_numbers() -> void:
	var of := item()
	if of == null or not _parts.visible:
		return
	var with: Dictionary = screen.numbers_with_item()
	bar.moves.assign(of.moves.filter(func(one: Resource) -> bool: return one is WeaponMove) if chosen != CHARGED else [of.charged])
	bar.chosen = 0 if chosen == CHARGED else chosen
	bar.strike_time = with.get("sword_time", 0.14)
	bar.rest_time = with.get("sword_rest", 0.22)
	bar.queue_redraw()
	view.with = with
	view.without = {}
	view.only = move()
	view.is_charged = chosen == CHARGED or (of.moves.is_empty() and of.charged != null)
	view.foe = screen.somebody()
	view.start()
	_facts.text = facts(with)


func facts(with: Dictionary) -> String:
	var parts := PackedStringArray()
	var one := move()
	var base: float = with.get("sword_damage", 1)
	if one:
		var seconds := bar.length(one)
		var many := one.shots if one.kind == SHOT else 1
		var done := base * one.damage
		parts.append("%s: %s%s damage" % [one.name, ValueList.short(snappedf(done, 0.1)), " × %d" % many if many > 1 else ""])
		if chosen == CHARGED:
			parts.append("after holding for %s s; the usual round does %s in that time" % [ValueList.short(item().charge_time), ValueList.short(snappedf(GearRules.round_of(with)["per_second"] * (item().charge_time + seconds), 0.1))])
		else:
			parts.append("%.2f s, so %s per second" % [seconds, ValueList.short(snappedf(done * many / maxf(seconds, 0.02), 0.1))])
	else:
		var whole := GearRules.round_of(with)
		parts.append("One round: %d hits, %s damage in %.2f s" % [whole["hits"], ValueList.short(snappedf(whole["damage"], 0.1)), whole["seconds"]])
		parts.append("that is %s per second" % ValueList.short(snappedf(whole["per_second"], 0.1)))
	return ", ".join(parts) + "."


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _parts and _parts.visible:
		bar.now = view.now() if chosen < 0 or view.now()[0] < 0 else [chosen, view.now()[1]]
		bar.queue_redraw()
