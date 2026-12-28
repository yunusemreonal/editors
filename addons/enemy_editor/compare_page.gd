@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The page "Compare": every enemy is fought many times by the same player. Who takes long, who hurts, and is it worth it?
## An enemy that is dragged to another place is changed until its fights are like that.

const Maker = preload("maker_page.gd")
const View = preload("balance_view.gd")
const Fitter = preload("res://addons/battle_rows/enemy_fitter.gd")
const Recipes = preload("res://addons/battle_rows/enemy_recipes.gd")
const Trial = preload("res://mechanics/enemies/trial_fight.gd")

## func(key of an enemy)
var open := Callable()

var _view: View
var _tree: Tree
var _info: VBoxContainer
var _status: Label
var _player_place: HBoxContainer
var _family_place: HBoxContainer
var _outfit_row: HFlowContainer
var _items: Dictionary[String, GearItem] = {}
var _player := ""
var _family := ""
var _chosen := ""
var _fitter := Fitter.new()
var _todo: Array[String] = []
## key -> {def, time, lost, won, mark}; mark tells whether the enemy was changed since.
var _known := {}
var _mark := 0
## The enemy that is made to fit, what it was, and what was wanted.
var _fits := ""
var _fitted := {}


func _build(into: Control) -> void:
	var all := VBoxContainer.new()
	into.add_child(all)
	var top := HFlowContainer.new()
	all.add_child(top)
	top.add_child(caption("Fought by"))
	_player_place = HBoxContainer.new()
	top.add_child(_player_place)
	top.add_child(caption("Family"))
	_family_place = HBoxContainer.new()
	top.add_child(_family_place)
	button(top, "Fight again", func() -> void:
		_known.clear()
		refresh())
	_status = caption("")
	_status.modulate = Color(1, 1, 1, 0.65)
	top.add_child(_status)
	_outfit_row = HFlowContainer.new()
	section(all, "What the player wears", false).add_child(_outfit_row)
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(split)
	var left := VSplitContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.2
	split.add_child(left)
	_view = View.new()
	_view.unit = unit
	_view.custom_minimum_size = Vector2(260, 200) * unit
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.size_flags_stretch_ratio = 1.6
	_view.picked.connect(choose)
	_view.wanted.connect(fit)
	left.add_child(_view)
	_tree = Tree.new()
	_tree.columns = 6
	_tree.hide_root = true
	_tree.column_titles_visible = true
	_tree.custom_minimum_size.y = 90 * unit
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.select_mode = Tree.SELECT_ROW
	var titles := ["Enemy", "Fight", "Health lost", "Per 10 s", "Coins", "Per health"]
	var tips := ["", "Seconds until one of them falls", "How much health a fight costs the player", "Health lost in ten seconds of fighting", "What it leaves behind, on average", "Coins for each health the player loses: is it worth it?"]
	for i in titles.size():
		_tree.set_column_title(i, titles[i])
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_expand(i, i == 0)
		_tree.set_column_custom_minimum_width(i, roundi([110, 52, 78, 66, 52, 74][i] * unit))
		_tree.set_column_title_tooltip_text(i, tips[i])
		_tree.set_column_clip_content(i, true)
	_tree.item_selected.connect(func() -> void: choose(_tree.get_selected().get_metadata(0)))
	_tree.item_activated.connect(func() -> void: open.call(_tree.get_selected().get_metadata(0)))
	left.add_child(_tree)
	_info = scroll_box(split)
	_info.get_parent().custom_minimum_size.x = 210 * unit


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_plain()
	_items = GearItem.everything()
	fit_outfit(_items)
	fill_outfit(_outfit_row, _items, refresh)
	if _player not in Trial.alone():
		_player = Trial.judge()
	clear(_player_place)
	_player_place.add_child(options(Trial.alone().map(func(key: String) -> String: return MadeLists.title(EnemyLists.PLAYERS, key)), Trial.alone().find(_player), func(at: int) -> void:
		_player = Trial.alone()[at]
		refresh()))
	clear(_family_place)
	var family := record_picker(EnemyLists.FAMILIES, _family, func(key: String) -> void:
		_family = key
		refresh(), "All")
	family.custom_minimum_size.x = 140 * unit
	_family_place.add_child(family)
	var mark := [_player, _hash(numbers()), Trial.rule("quick")].hash()
	if mark != _mark:
		_known.clear()
		_mark = mark
	_todo.clear()
	for key in keys():
		var foe: EnemyDef = read(key)
		if _family and foe.family != _family:
			continue
		if not _known.has(key) or _known[key]["mark"] != _state(foe):
			_known.erase(key)
			_todo.append(key)
	if _todo and _fits == "":
		_begin_next()
	_show()


func folder() -> String:
	return EnemyDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EnemyDef


func numbers() -> Dictionary:
	return GearRules.numbers(plain_numbers, outfit_items(_items))


## Resources in it (the kit) count by what is worn.
func _hash(from: Dictionary) -> int:
	return [HeroBrain.NUMBERS.map(func(key: String) -> Variant: return from.get(key)), outfit].hash()


## Everything about an enemy that counts in a fight, as one number.
func _state(foe: EnemyDef) -> int:
	return str(EnemyLists.values_of(foe), foe.attacks.map(func(one: Resource) -> Dictionary: return EnemyLists.values_of(one) if one else {}),
		foe.phases.map(func(one: Resource) -> Dictionary: return EnemyLists.values_of(one) if one else {}),
		foe.powers.map(func(one: Resource) -> Dictionary: return EnemyLists.values_of(one) if one else {})).hash()


func _begin_next() -> void:
	_fitter.measure(read(_todo[0]), numbers(), _player)


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _fitter.is_done and _todo.is_empty():
		return
	if _fitter.is_done:
		_begin_next()
	if _fitter.work(14):
		if _fits:
			_end_fit()
		elif _todo:
			_take(_todo.pop_front(), _fitter.result)
			if _todo:
				_begin_next()
			_show()
	_tell()


func _tell() -> void:
	_status.text = "Changing %s... %d%%" % [read(_fits).name, roundi(_fitter.progress() * 100.0)] if _fits else "%d still to fight..." % _todo.size() if _todo else ""


func _take(key: String, result: Dictionary) -> void:
	var foe: EnemyDef = read(key)
	if foe:
		_known[key] = {"def": foe, "time": result["time"], "lost": result["lost"], "won": result["won"], "mark": _state(foe)}


func _show() -> void:
	var shown := {}
	for key: String in _known:
		var foe: EnemyDef = read(key)
		if foe and (_family == "" or foe.family == _family):
			_known[key]["def"] = foe
			shown[key] = _known[key]
	_view.health = float(plain_numbers.get("health", 0))
	_view.chosen = _chosen
	_view.show_foes(shown)
	_tree.clear()
	var root := _tree.create_item()
	var order := shown.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return shown[a]["lost"] > shown[b]["lost"])
	for key: String in order:
		var one: Dictionary = shown[key]
		var row := _tree.create_item(root)
		row.set_metadata(0, key)
		row.set_icon(0, one["def"].picture)
		row.set_icon_max_width(0, roundi(20 * unit))
		var coins := Recipes.number_of(one["def"], "coins")
		var cells := [one["def"].name, "%.0f s" % one["time"], "%.1f" % one["lost"], "%.1f" % (one["lost"] / maxf(one["time"], 0.1) * 10.0), String.num(coins, 1).trim_suffix(".0"), "%.1f" % (coins / one["lost"]) if one["lost"] >= 0.1 else "–"]
		for i in cells.size():
			row.set_text(i, cells[i])
	_show_info()
	_tell()


func choose(key: String) -> void:
	_chosen = key
	_view.chosen = key
	_view.queue_redraw()
	_show_info.call_deferred()


func _show_info() -> void:
	clear(_info)
	if not _known.has(_chosen):
		label(_info, "Every dot is an enemy, fought %d times. Click one to see more. Drag it to another place and its health, damage and times are changed until its fights are like that." % Trial.rule("quick"), "dim")
		return
	var one: Dictionary = _known[_chosen]
	var foe: EnemyDef = one["def"]
	label(_info, foe.name, "title")
	label(_info, "A fight takes %.0f s and costs the player %.1f health." % [one["time"], one["lost"]])
	button(_info, "Open it", func() -> void: open.call(_chosen)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label(_info, "It should be", "title")
	var time := number_box(maxf(roundf(one["time"]), 1.0), 1, 600, 1, func(_to: float) -> void: pass)
	time.suffix = "s"
	choice_row(_info, "A fight takes", time)
	var lost := number_box(snappedf(one["lost"], 0.1), 0, 1000, 0.1, func(_to: float) -> void: pass)
	choice_row(_info, "Health lost", lost)
	button(_info, "Change it until it is", func() -> void: fit(_chosen, time.value, lost.value), "The same as dragging the dot").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if _fitted.get("key", "") == _chosen:
		label(_info, "What was changed", "title")
		label(_info, _fitted["words"])
		button(_info, "As it was before", take_back).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## Changes an enemy until its fights take this long and cost this much health.
func fit(key: String, time: float, lost: float) -> void:
	if _fits:
		return
	_chosen = key
	_fits = key
	_fitter.fit(read(key), numbers(), _player, lost, time)
	_fitted = {}


func _end_fit() -> void:
	var foe: EnemyDef = read(_fits)
	var before := foe.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as EnemyDef
	Fitter.take_over(_fitter.foe, foe)
	save(foe)
	var words := PackedStringArray()
	if before.health != foe.health:
		words.append("Health: %d → %d" % [before.health, foe.health])
	if before.touch_damage != foe.touch_damage:
		words.append("Touching it: %d → %d" % [before.touch_damage, foe.touch_damage])
	for at in foe.attacks.size():
		var now: EnemyAttack = foe.attacks[at]
		var old: EnemyAttack = before.attacks[at]
		if now and old.damage != now.damage:
			words.append("%s: damage %d → %d" % [now.name, old.damage, now.damage])
		if now and not is_equal_approx(old.ready_time, now.ready_time):
			words.append("%s: gets ready in %.2f → %.2f s" % [now.name, old.ready_time, now.ready_time])
	if words.is_empty():
		words.append("Nothing: it was as near as it gets.")
	if _fitter.is_too_easy():
		words.append("\n" + Maker.TOO_EASY)
	_fitted = {"key": _fits, "before": before, "words": "\n".join(words)}
	var key := _fits
	_fits = ""
	_take(key, _fitter.result)
	_show()


func take_back() -> void:
	var foe: EnemyDef = read(_fitted["key"])
	Fitter.take_over(_fitted["before"], foe)
	save(foe)
	_fitted = {}
	refresh()
