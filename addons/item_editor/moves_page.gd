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
const Lists = preload("weapon_lists.gd")
const MoveRows = preload("res://addons/battle_rows/move_rows.gd")
const SHOT := WeaponMove.Kind.SHOT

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
	var can: bool = of != null and of.use == GearItem.Use.WORN and (of.is_weapon() or of.held or of.charged)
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
	screen.starts_menu(_row, "+ Move ▾", Lists.MOVE_STARTS, Callable(), add_move)
	if of.charged == null:
		screen.starts_menu(_row, "+ Charged ▾", Lists.MOVE_STARTS, Callable(), add_charged)
	screen.starts_menu(_row, "Start from ▾", Lists.COMBO_STARTS, Callable(), start_from)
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


## A move of the list of ready moves; its name is that of the record if it has none itself.
static func _made(start: String) -> WeaponMove:
	return Lists.move_from({"name": MadeLists.title(Lists.MOVE_STARTS, start)}.merged(MadeLists.value(Lists.MOVE_STARTS, start, "move"), true))


func add_move(start: String) -> void:
	screen.remember()
	var of := item()
	var made := _made(start)
	# The usual swing stays the first one.
	if of.moves.is_empty() and of.charged == null and EnemyLists.values_of(made).size() > 1:
		of.moves.append(Lists.move_from({"name": "Swing"}))
	of.moves.append(made)
	chosen = of.moves.size() - 1
	screen.changed(true)


func add_charged(start: String) -> void:
	screen.remember()
	item().charged = _made(start)
	item().charged.damage *= Lists.rule("charged")
	chosen = CHARGED
	screen.changed(true)


func start_from(start: String) -> void:
	screen.remember()
	var of := item()
	of.moves.clear()
	for settings: Dictionary in MadeLists.value(Lists.COMBO_STARTS, start, "moves"):
		of.moves.append(Lists.move_from(settings))
	var charged: Dictionary = MadeLists.value(Lists.COMBO_STARTS, start, "charged")
	if charged:
		of.charged = Lists.move_from(charged)
	chosen = ALL
	screen.changed(true)


## Keeps the whole round for other weapons.
func keep_round() -> void:
	var of := item()
	screen.ask_name(of.name, "\"Start from\" then offers these moves.", func(title: String, _about: String) -> void: write_round(title))


func write_round(title: String) -> void:
	var of := item()
	screen.write_record(Lists.COMBO_STARTS, title, {"moves": of.moves.filter(func(one: Resource) -> bool: return one is WeaponMove).map(Lists.settings_of), "charged": Lists.settings_of(of.charged)})


func _weapon_form(of: GearItem) -> void:
	var sides: HFlowContainer = screen.flow(_form)
	var box: VBoxContainer = screen.side_section(sides, "The weapon")
	screen.choice_row(box, "Damage", screen.kind_picker(of, "damage_kind"))
	if of.moves.size() > 1:
		screen.numbers_row(box, of, "combo_time", 0, 5, 0.05, "Next move if", "s", "The player has to strike again within this time; otherwise it begins with the first move")
	if of.charged:
		screen.numbers_row(box, of, "charge_time", 0.1, 5, 0.05, "Hold for", "s", "Then letting go brings the charged move")
	var kept: HFlowContainer = screen.flow(box)
	if of.moves:
		screen.button(kept, "Keep the round...", keep_round, "Other weapons can then start from it")
	if of.is_weapon():
		screen.button(kept, "Keep as a weapon kind...", func() -> void: screen.keep_kind(of), "The New weapon page then makes weapons like this one")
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
	if chosen == CHARGED:
		screen.button(top, "☆", func() -> void: screen.ask_name(one.name, "\"Holding the button\" on the New weapon page then offers it.", func(title: String, _about: String) -> void: screen.write_record(Lists.HOLDS, title, {"move": Lists.settings_of(one)})), "Keep it for the New weapon page")
	else:
		screen.button(top, "☆", func() -> void: screen.ask_name(one.name, "\"+ Move\" then offers it.", func(title: String, _about: String) -> void: screen.write_record(Lists.MOVE_STARTS, title, {"move": Lists.settings_of(one)})), "Keep it in the menu + Move")
	screen.button(top, "Remove", _remove)
	MoveRows.fill(screen, _form, one)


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
