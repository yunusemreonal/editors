@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The page "Enemies". Edit: strength, movement, what it leaves behind. Attacks: how long each part takes and what it hits.
## Phases: how it changes when it loses health. Powers: what happens when it dies or is hurt, and what it is weak against.
## Try it: fight it yourself, or let players of different skill fight it many times. Table: all enemies at once.
## Every enemy is one file in res://enemies/; changes are saved right away.

const Bar = preload("attack_bar.gd")
const Shape = preload("attack_shape.gd")
const PhaseBar = preload("phase_bar.gd")
const SizeView = preload("size_view.gd")
const AmongView = preload("among_view.gd")
const TryPage = preload("res://addons/battle_rows/try_page.gd")
const Recipes = preload("res://addons/battle_rows/enemy_recipes.gd")
const Trial = preload("res://mechanics/enemies/trial_fight.gd")

## func(key of an enemy): opens the Enemy Maker for versions of it, or the Figures page to draw it.
var open_maker := Callable()
var open_figure := Callable()

# Attacks
var _attack_row: HFlowContainer
var _bar: Bar
var _shape: Shape
var _attack_form: VBoxContainer
var _attack := 0
var _now := 0.0

# Phases and powers
var _phase_bar: PhaseBar
var _phase_grid: GridContainer
var _phase_form: VBoxContainer
var _phase := 0
var _powers: VBoxContainer

# Trying it
var _play: TryPage
var _outfit_row: HFlowContainer
var _items: Dictionary[String, GearItem] = {}
var _others_row: HFlowContainer
var _results: VBoxContainer
## Player -> {fights, won, lost, time, damage_by, used, landed}
var _score := {}
var _is_scoring := false
var _with := {}

var _size: SizeView
var _among: AmongView
var _words: Label


func folder() -> String:
	return EnemyDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EnemyDef


func thing_name() -> String:
	return "enemy"


func groups() -> Dictionary:
	return EnemyLists.FAMILIES


func group_of(thing: Resource) -> String:
	return thing.family


func list_icon(thing: Resource) -> Texture2D:
	return thing.picture


func problems_of(thing: Resource) -> PackedStringArray:
	return thing.problems()


func make_new(title: String) -> Resource:
	var made := EnemyDef.new()
	made.name = title
	return made


# --- The screen ---------------------------------------------------------------


func build_more(above: Container) -> void:
	button(above, "Make one for me...", func() -> void: open_maker.call(""), "The Enemy Maker: choose a role, get a whole enemy with attacks and a picture").alignment = HORIZONTAL_ALIGNMENT_LEFT
	_build_attacks()
	_build_phases()
	var page := VBoxContainer.new()
	page.name = "Powers"
	pages.add_child(page)
	_powers = scroll_box(page)
	_build_trial()
	pages.tab_changed.connect(func(_tab: int) -> void:
		_build_page()
		if _play.arena.is_visible_in_tree() and _play.arena.trial == null:
			restart())


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_plain()
	read_values()
	_items = GearItem.everything()
	fit_outfit(_items)
	_play.refresh()
	_fill_others()
	super()
	_build_page()
	_show()
	_forget_trial()


func select(key: String) -> void:
	_attack = 0
	_phase = 0
	super(key)


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_build_all.call_deferred()
	else:
		_show()
	_forget_trial()


func _build_all() -> void:
	_show_selected()
	_build_page()
	_show()


## The rows of the page that is open; the others are built when they are opened.
func _build_page() -> void:
	if pages.get_current_tab_control() == null:
		return
	match str(pages.get_current_tab_control().name):
		"Attacks":
			_build_attack_form()
		"Phases":
			_build_phase_form()
		"Powers":
			_build_powers()
		"Try it":
			fill_outfit(_outfit_row, _items, _forget_trial)


## Everything that only looks at the numbers.
func _show() -> void:
	_phase_bar.def = def
	_phase_bar.queue_redraw()
	fresh_power_words(_powers, true)
	fresh_power_words(_phase_form, true)
	_bar.attack = attack()
	_bar.queue_redraw()
	_shape.def = def
	_shape.attack = attack()
	_shape.queue_redraw()
	if is_instance_valid(_size):
		_size.show_def(def)
		_among.show_def(def)
		_words.text = facts() if def else ""
	var found: PackedStringArray = def.problems() if def else PackedStringArray()
	_warnings.text = "⚠ " + "\n⚠ ".join(found) if found else ""
	_warnings.visible = not found.is_empty()


func _delete_note(key: String) -> String:
	var where := rooms_of(key)
	var called := PackedStringArray()
	for other: String in keys():
		var foe: EnemyDef = read(other)
		if other != key and (foe.attacks.any(func(one: EnemyAttack) -> bool: return one and one.enemy == key) or foe.all_powers().any(func(one: FightPower) -> bool: return one.enemy == key)):
			called.append(foe.name)
	return "\n".join(PackedStringArray([
		"It stands in these rooms: %s." % ", ".join(where) if where else "",
		"It is called by: %s." % ", ".join(called) if called else ""])).strip_edges()


## Names of the rooms where it stands.
func rooms_of(key: String) -> PackedStringArray:
	var where := PackedStringArray()
	var rooms := DungeonRoom.all()
	for room in rooms:
		if rooms[room].things.any(func(thing: DungeonThing) -> bool: return thing and thing.does() == "enemy" and thing.enemy == key):
			where.append(rooms[room].name)
	return where


func table_columns() -> Array[Dictionary]:
	return [
		{"key": "name", "title": "Name", "type": "text"},
		{"key": "family", "title": "Family", "type": "choice", "list": EnemyLists.FAMILIES},
		{"key": "rank", "title": "Rank", "type": "choice", "list": EnemyLists.RANKS},
		{"key": "health", "title": "Health", "type": "whole"},
		{"key": "strongest", "title": "Strongest hit", "type": "number", "fixed": true, "get": func(foe: EnemyDef) -> float: return Recipes.strongest(foe)},
		{"key": "speed", "title": "Speed", "type": "number"},
		{"key": "touch_damage", "title": "Touching it", "type": "whole"},
		{"key": "coins_from", "title": "Coins from", "type": "whole"}, {"key": "coins_to", "title": "Coins to", "type": "whole"},
		{"key": "heart_chance", "title": "A heart, %", "type": "number", "get": func(foe: EnemyDef) -> float: return foe.heart_chance * 100.0, "set": func(foe: EnemyDef, to: Variant) -> void: foe.heart_chance = clampf(to / 100.0, 0.0, 1.0)},
		{"key": "before", "title": "Until it sees you", "type": "choice", "list": EnemyLists.IDLES},
		{"key": "walks", "title": "Then it comes", "type": "choice", "list": EnemyLists.WALKS},
		{"key": "sight", "title": "Sees up to", "type": "number"},
		{"key": "keeps_distance", "title": "Keeps distance", "type": "number"},
		{"key": "pushed", "title": "Pushed back", "type": "number"}, {"key": "stunned", "title": "Stopped for", "type": "number"},
		{"key": "shield", "title": "Shield", "type": "number"},
		{"key": "flies", "title": "Flies", "type": "flag"},
		{"key": "tall", "title": "Height", "type": "number"}, {"key": "body", "title": "Half width", "type": "number"},
		{"key": "attacks", "title": "Attacks", "type": "text", "fixed": true, "get": func(foe: EnemyDef) -> String: return ", ".join(PackedStringArray(foe.attacks.filter(func(one: EnemyAttack) -> bool: return one != null).map(func(one: EnemyAttack) -> String: return one.name)))},
		{"key": "dies", "title": "When it dies", "type": "choice", "list": EnemyLists.DEATHS},
		{"key": "note", "title": "Note", "type": "text"},
	]


# --- Edit ---------------------------------------------------------------------


## Shorter: a number of the enemy itself in the form.
func _amount(key: String, low: float, high: float, step: float, ending := "", tip := "") -> Callable:
	return func(box: Control, title: String) -> void: number_row(box, title, def, key, low, high, step, ending, tip)


## A share, shown in percent.
func share_row(parent: Control, title: String, target: Resource, key: String, tip := "", most := 100.0) -> void:
	var box := number_box(target.get(key) * 100.0, 0, most, 1, func(to: float) -> void:
		remember()
		target.set(key, maxf(to / 100.0, 0.0))
		changed())
	box.suffix = "%"
	box.tooltip_text = tip
	titled(parent, title, box).get_child(0).tooltip_text = tip


func _heading(box: Control, title: String) -> void:
	label(box, title, "title")


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"look": ["Name", _build_look],
		"family": ["Family", func(into: Control, title: String) -> void: record_row(into, title, def, "family", EnemyLists.FAMILIES, "(none)", "The heading it stands under; a family can have a weakness")],
		"rank": ["Rank", func(into: Control, title: String) -> void: record_row(into, title, def, "rank", EnemyLists.RANKS, "", "Where its health is shown, and how much stronger that makes it")],
		"size": ["Size", func(into: Control, title: String) -> void:
			var row := HFlowContainer.new()
			row.add_child(number(def, "tall", 8, 400, 1, "high", "px"))
			row.add_child(number(def, "body", 4, 120, 1, "half width", "px"))
			titled(into, title, row).get_child(0).tooltip_text = "Half width: the part of it that can be hit, the white circle on the right"],
		"note": ["Note", func(into: Control, title: String) -> void: titled(into, title, area(def, "note", "For you; the game does not show it", 30))],
		"strength": ["Strength", _heading],
		"health": ["Health", func(into: Control, title: String) -> void: number_row(into, title, def, "health", 1, 1000, 1, "→ %d" % def.most_health() if def.most_health() != def.health else "", "→: what its rank makes of it")],
		"touch": ["Touching it", _build_touch],
		"pushed": ["Pushed back", _amount("pushed", 0, 2, 0.05, "×", "1: as usual, 0: the sword does not move it")],
		"stunned": ["A hit stops it for", _amount("stunned", 0, 2, 0.05, "s", "0: nothing interrupts it")],
		"idle": ["Until it sees you", _heading],
		"before": ["It", _build_before],
		"sight": ["Sees up to", _amount("sight", 0, 2000, 1, "px")],
		"calls": ["Wakes others", _amount("calls", 0, 2000, 5, "px", "When it notices the player, others this close notice, too. 0: nobody")],
		"gives_up": ["Gives up after", _amount("gives_up_after", 0, 60, 0.5, "s", "Seconds without seeing the player")],
		"leash": ["Goes back after", _amount("leash", 0, 5000, 10, "px", "So far it follows the player away from its place. 0: everywhere")],
		"then": ["Then", _heading],
		"walks": ["It comes", func(into: Control, title: String) -> void: record_row(into, title, def, "walks", EnemyLists.WALKS)],
		"speed": ["Speed", _amount("speed", 0, 600, 1, "px/s")],
		"distance": ["Keeps distance", _amount("keeps_distance", 0, 1000, 1, "px", "0: comes as close as it can. For those who shoot.")],
		"flees": ["Flees below", func(into: Control, title: String) -> void: share_row(into, title, def, "flees_below", "Of its health. 0: never")],
		"flies": ["Flies", func(into: Control, title: String) -> void:
			flag_row(into, title, def, "flies", "over pits and spikes", "", true)
			if def.flies:
				number_row(into, "", def, "lift", 0, 200, 1, "px", "Above the floor")],
		"leaves": ["Leaves behind", _heading],
		"coins": ["Coins", func(into: Control, title: String) -> void:
			var row := HFlowContainer.new()
			row.add_child(number(def, "coins_from", 0, 1000, 1))
			row.add_child(number(def, "coins_to", 0, 1000, 1, "to"))
			titled(into, title, row)],
		"heart": ["A heart", func(into: Control, title: String) -> void: share_row(into, title, def, "heart_chance", "How often")],
		"drops": ["Items", _build_drops],
		"changes": ["The game changes", func(into: Control, title: String) -> void:
			var rows := VBoxContainer.new()
			titled(into, title, rows).get_child(0).tooltip_text = "When it falls: a gate opens, a quest goes on..."
			changes_box(rows, def.changes)],
		"rules": ["Only there if", _heading],
		"checks": ["All of these are true", func(into: Control, title: String) -> void:
			var rows := VBoxContainer.new()
			titled(into, title, rows).get_child(0).tooltip_text = "Without a condition it is always there"
			checks_box(rows, def.checks)],
		"looks": ["Look and sound", _heading],
		"dies": ["When it dies it", func(into: Control, title: String) -> void: record_row(into, title, def, "dies", EnemyLists.DEATHS)],
		"tint": ["Colored", func(into: Control, title: String) -> void: color_row(into, title, def, "tint")],
		"hop": ["Hops while walking", _amount("hop", 0, 60, 0.5, "px")],
		"sounds": ["Sounds", _build_sounds],
	})


func _build_look(into: Control, title: String) -> void:
	var row := HBoxContainer.new()
	into.add_child(row)
	row.add_child(picture_slot("picture", 72.0))
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(beside)
	beside.add_child(line(def, "name", title))
	var tools := HFlowContainer.new()
	beside.add_child(tools)
	button(tools, "Draw it...", func() -> void: open_figure.call(def.id()), "The page Figures: put it together from parts")
	button(tools, "Versions of it...", func() -> void: open_maker.call(def.id()), "The Enemy Maker: a fire one, a big one, a king...")


func _build_touch(into: Control, title: String) -> void:
	var row := HFlowContainer.new()
	row.add_child(number(def, "touch_damage", 0, 100, 1, "", "damage"))
	if def.touch_damage > 0:
		row.add_child(kind_picker(def, "touch_kind"))
	row.add_child(effect_picker(def, "touch_effect"))
	titled(into, title, row).get_child(0).tooltip_text = "What happens when the player runs into it"


func _build_before(into: Control, title: String) -> void:
	record_row(into, title, def, "before", EnemyLists.IDLES)
	if def.idle("does") == EnemyDef.Before.HIDES:
		number_row(into, "Comes out at", def, "hidden_until", 10, 1000, 5, "px", "When the player is this close")
		titled(into, "Hidden it looks like", picture_slot("hidden_picture", 48.0))


func _build_sounds(into: Control, title: String) -> void:
	var rows := VBoxContainer.new()
	titled(into, title, rows).get_child(0).tooltip_text = "Empty: the usual ones of the game"
	for pair: Array in [["sound_notices", "It notices you"], ["sound_hurt", "It is hurt"], ["sound_dies", "It dies"]]:
		var row := HBoxContainer.new()
		rows.add_child(row)
		row.add_child(caption(pair[1], 100))
		sound_of(row, def, pair[0])
		if row.get_child_count() > 1:
			row.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Items it may leave behind; made in the Items screen.
func _build_drops(into: Control, title: String) -> void:
	var things: Array[Dictionary] = []
	var items := BagItem.all()
	for key in items:
		things.append({"key": key, "title": items[key].name, "group": "", "icon": items[key].icon})
	var rows := VBoxContainer.new()
	titled(into, title, rows)
	for drop: ItemDrop in def.drops:
		if drop == null:
			continue
		var line_of := HBoxContainer.new()
		rows.add_child(line_of)
		var row := flow(line_of)
		row.add_child(picker(things, drop.item, func(key: String) -> void:
			remember()
			drop.item = key
			changed()))
		var often := number_box(drop.chance * 100.0, 1, 100, 1, func(to: float) -> void:
			remember()
			drop.chance = clampf(to / 100.0, 0.0, 1.0)
			changed())
		often.suffix = "%"
		row.add_child(often)
		row.add_child(number(drop, "least", 1, 100, 1, "pieces"))
		row.add_child(number(drop, "most", 1, 100, 1, "to"))
		var only := line(drop, "one_of", "only one of")
		only.tooltip_text = "Items with the same word here: only one of them falls.\nEmpty: it falls or not on its own."
		only.custom_minimum_size.x = 84 * unit
		row.add_child(only)
		button(line_of, "×", func() -> void:
			remember()
			def.drops.erase(drop)
			changed(true), "Remove").size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button(rows, "+ Item", func() -> void:
		remember()
		var made := ItemDrop.new()
		made.item = things[0]["key"] if things else ""
		def.drops.append(made)
		changed(true), "It may leave this item behind" if things else "Make items in the Items screen first").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


# --- What follows from it -----------------------------------------------------


func build_facts(box: VBoxContainer) -> void:
	_size = SizeView.new()
	_size.unit = unit
	_size.custom_minimum_size = Vector2(180, 170) * unit
	_size.move_started.connect(remember)
	_size.size_changed.connect(func(key: String, to: float) -> void:
		def.set(key, to)
		changed())
	_size.move_ended.connect(changed.bind(true))
	box.add_child(_size)
	label(box, "Among all enemies", "title")
	_among = AmongView.new()
	_among.unit = unit
	_among.tooltip_text = " "
	box.add_child(_among)
	label(box, "What that means", "title")
	_words = label(box, facts())
	var where := rooms_of(def.id())
	label(box, "Stands in: %s." % ", ".join(where) if where else "It stands in no room yet.", "dim")
	_size.show_def(def)
	_among.show_def(def)


## The facts keep their boxes while a number changes: a dragged dot would lose the mouse otherwise.
func _show_facts() -> void:
	if def and is_instance_valid(_size) and _size.def == def and _facts.get_child_count() > 0:
		return
	super()


func _show_selected() -> void:
	clear(_facts)
	_size = null
	super()


## The strength of the enemy next to that of the player.
func facts() -> String:
	var parts := PackedStringArray()
	var hits := ceili(def.most_health() / maxf(float(Store.start_value("sword_damage", 1)) * def.takes_of(""), 0.01))
	parts.append("Falls after %d hit%s with the sword." % [hits, "" if hits == 1 else "s"])
	var most := Recipes.strongest(def)
	if most > 0:
		parts.append("The player falls after %d hits." % ceili(float(Store.start_value("health", 1)) / most))
	var walk := float(Store.start_value("walk_speed", 1))
	var speed: float = def.speed * def.of_rank("speed") * MadeLists.value(EnemyLists.WALKS, def.walks, "speed")
	parts.append("Nobody can run away from it." if speed > walk else "It walks at %d%% of the player's speed." % roundi(speed / maxf(walk, 1.0) * 100.0))
	for now: EnemyAttack in def.attacks:
		if now and now.does() in [EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE]:
			var needs := maxf(now.reach - def.body, 0.0) / maxf(walk, 1.0)
			parts.append("%s: walking out of it takes up to %.1f s, the player has %.1f s." % [now.name, needs, now.ready_time])
	if def.family:
		for pair: Array in [["weak", "weak"], ["strong", "strong"]]:
			var kinds: Array = MadeLists.value(EnemyLists.FAMILIES, def.family, pair[0])
			if kinds:
				parts.append("Its family is %s against %s." % [pair[1], ", ".join(PackedStringArray(kinds.map(func(kind: String) -> String: return BattleLists.damage_name(kind))))])
	return "\n".join(parts)


# --- Attacks ------------------------------------------------------------------


func _build_attacks() -> void:
	var page := VBoxContainer.new()
	page.name = "Attacks"
	pages.add_child(page)
	_attack_row = HFlowContainer.new()
	page.add_child(_attack_row)
	_bar = Bar.new()
	_bar.unit = unit
	_bar.custom_minimum_size.y = 62 * unit
	_bar.move_started.connect(remember)
	_bar.time_changed.connect(func(key: String, seconds: float) -> void:
		attack().set(key, seconds)
		changed())
	_bar.move_ended.connect(changed.bind(true))
	page.add_child(_bar)
	_shape = Shape.new()
	_shape.unit = unit
	_shape.custom_minimum_size = Vector2(200, 160) * unit
	_shape.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shape.move_started.connect(remember)
	_shape.shape_changed.connect(func(key: String, to: float) -> void:
		attack().set(key, to)
		changed())
	_shape.move_ended.connect(changed.bind(true))
	page.add_child(_shape)
	_attack_form = scroll_box(page)
	_attack_form.get_parent().size_flags_stretch_ratio = 1.4


func attack() -> EnemyAttack:
	return def.attacks[_attack] if def and _attack >= 0 and _attack < def.attacks.size() else null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _bar.is_visible_in_tree() and attack():
		_now += delta
		# A short pause before it begins again; a shot may fly for a while.
		if _now > maxf(attack().total_time(), attack().ready_time + _afterwards()) + 0.5:
			_now = 0.0
		_bar.now = minf(_now, attack().total_time())
		_shape.now = _now
		_bar.queue_redraw()
		_shape.queue_redraw()
	if _is_scoring:
		_score_some()


## Seconds something is still going on after it hit: shots that fly, places that burn.
func _afterwards() -> float:
	match attack().does():
		EnemyAttack.Kind.SHOT:
			return attack().hit_length() + minf(attack().reach / maxf(attack().shot_speed, 1.0), 1.6)
		EnemyAttack.Kind.GROUND:
			return attack().mark_time + maxf(attack().mark_stays, 0.2)
		EnemyAttack.Kind.BLINK:
			return 0.6
	return 0.0


## start: key of EnemyLists.ATTACK_STARTS
func add_attack(start: String) -> void:
	if def == null:
		return
	remember()
	Recipes.add_attack(def, start, maxf(Recipes.strongest(def) / def.of_rank("damage"), 1.0) if def.attacks else 1.0, _smaller_one())
	pick_attack(def.attacks.size() - 1)
	changed(true)


func pick_attack(at: int) -> void:
	_attack = at
	_now = 0.0
	_build_attack_form.call_deferred()
	_show()


## Another attack that is like this one, of this or another enemy.
func put_attack(from: EnemyAttack, at: int) -> void:
	remember()
	var copy := from.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as EnemyAttack
	copy.name = Recipes.free_name(def, from.name)
	copy.phases = PackedInt32Array() if from not in def.attacks else copy.phases
	if copy.then and def.attack_named(copy.then) == null:
		copy.then = ""
	def.attacks.insert(at, copy)
	pick_attack(at)
	changed(true)


func move_attack(by: int) -> void:
	var to := _attack + by
	if to < 0 or to >= def.attacks.size():
		return
	remember()
	var now: Resource = def.attacks.pop_at(_attack)
	def.attacks.insert(to, now)
	pick_attack(to)
	changed(true)


## A menu with the attacks of all other enemies.
func _others_menu(parent: Control) -> void:
	var menu := MenuButton.new()
	menu.text = "From another enemy ▾"
	menu.flat = false
	parent.add_child(menu)
	var found: Array[EnemyAttack] = []
	menu.about_to_popup.connect(func() -> void:
		var popup := menu.get_popup()
		popup.clear()
		found.clear()
		for key in keys():
			var foe: EnemyDef = read(key)
			if foe == def or foe.attacks.is_empty():
				continue
			popup.add_separator(foe.name)
			found.append(null)
			for one: EnemyAttack in foe.attacks:
				if one:
					popup.add_item(one.name)
					found.append(one))
	menu.get_popup().index_pressed.connect(func(at: int) -> void:
		if found[at]:
			put_attack(found[at], def.attacks.size()))


func _build_attack_form() -> void:
	clear(_attack_row)
	clear(_attack_form)
	if def == null:
		return
	_attack = clampi(_attack, 0, maxi(def.attacks.size() - 1, 0))
	for i in def.attacks.size():
		if def.attacks[i]:
			var item := button(_attack_row, def.attacks[i].name, pick_attack.bind(i), MadeLists.title(EnemyLists.ATTACKS, def.attacks[i].kind))
			item.icon = dot(def.attacks[i].warning_color() if def.attacks[i].damage_kind == "" else BattleLists.color_of(def.attacks[i].damage_kind))
			plain_icon(item)
			item.toggle_mode = true
			item.button_pressed = i == _attack
	starts_menu(_attack_row, "+ Attack ▾", EnemyLists.ATTACK_STARTS, Callable(), add_attack)
	_others_menu(_attack_row)
	var now := attack()
	if now == null:
		label(_attack_form, "It has no attack yet; it only hurts when it is touched." if def.touch_damage else "It has no attack yet.", "dim")
		return
	var top := flow(_attack_form)
	var title := line(now, "name", "Name of the attack")
	title.custom_minimum_size.x = 130 * unit
	# Others may be followed by it.
	title.text_changed.disconnect(title.text_changed.get_connections()[0]["callable"])
	title.text_changed.connect(func(text: String) -> void:
		_remember_once(title)
		for other: EnemyAttack in def.attacks:
			if other and other.then == now.name:
				other.then = text
		now.name = text
		changed())
	top.add_child(title)
	var kinds := record_picker(EnemyLists.ATTACKS, now.kind, func(to: String) -> void:
		remember()
		now.kind = to
		changed(true))
	kinds.size_flags_horizontal = Control.SIZE_FILL
	kinds.custom_minimum_size.x = 160 * unit
	top.add_child(kinds)
	button(top, "◀", move_attack.bind(-1), "Earlier in the list")
	button(top, "▶", move_attack.bind(1), "Later in the list")
	button(top, "Copy", func() -> void: put_attack(now, _attack + 1), "Another one like this")
	button(top, "☆ Keep as a start...", func() -> void: keep_as_start(now, EnemyLists.ATTACK_STARTS, now.name), "New attacks can then begin like this one, also in the Enemy Maker")
	button(top, "Remove", func() -> void:
		remember()
		def.attacks.erase(now)
		changed(true)).modulate = Color(1, 0.6, 0.55)
	form(flow(_attack_form), now, {
		"hit": ["Hit", func(sides: Control, words: String) -> void: _build_hit(sides, words, now)],
		"shape": ["Shape", func(sides: Control, words: String) -> void:
			if now.does() != EnemyAttack.Kind.SUMMON:
				_shape_rows(side_section(sides, words), now)],
		"when": ["When", func(sides: Control, words: String) -> void: _build_when(sides, words, now)],
		"meanwhile": ["Meanwhile", func(sides: Control, words: String) -> void: _build_meanwhile(sides, words, now)],
		"then": ["Followed by", func(sides: Control, words: String) -> void: _build_then(sides, words, now)],
		"look": ["Pictures and sound", func(sides: Control, words: String) -> void: _build_attack_look(sides, words, now)],
	})


func _build_hit(sides: Control, title: String, now: EnemyAttack) -> void:
	var does := now.does()
	if does == EnemyAttack.Kind.SUMMON:
		var who := side_section(sides, "Who comes")
		choice_row(who, "Enemy", enemy_picker(now, "enemy"))
		numbers_row(who, now, "shots", 1, 24, 1, "How many")
		numbers_row(who, now, "most", 1, 60, 1, "Not more than", "at once")
		return
	if does == EnemyAttack.Kind.BLINK:
		return
	var box := side_section(sides, title if does != EnemyAttack.Kind.HEAL else "Heals")
	numbers_row(box, now, "damage", 0, 100, 1, "Health" if does == EnemyAttack.Kind.HEAL else "Damage")
	if does != EnemyAttack.Kind.HEAL:
		choice_row(box, "Kind", kind_picker(now, "damage_kind"))
		numbers_row(box, now, "push", 0, 500, 1, "Pushes back", "px")
	choice_row(box, "Gives", effect_picker(now, "effect"))
	if now.effect:
		percent_row(box, now, "effect_chance", "in")


func _build_when(sides: Control, title: String, now: EnemyAttack) -> void:
	var box := side_section(sides, title)
	label(box, "The player is", "dim")
	var row := HFlowContainer.new()
	box.add_child(row)
	row.add_child(number(now, "from_distance", 0, 2000, 1))
	row.add_child(number(now, "to_distance", 0, 2000, 1, "to", "px away"))
	if def.attacks.size() > 1:
		numbers_row(box, now, "weight", 0, 10, 0.1, "Picked", "×", "Compared with its other attacks: 2 is picked twice as often as 1. 0: only when another one is followed by it")
	percent_row(box, now, "below", "Only below", "% health", "100%: always")
	numbers_row(box, now, "first_after", 0, 600, 0.5, "Not in the first", "s", "Of the fight")
	numbers_row(box, now, "most_uses", 0, 100, 1, "Not more than", "times", "In its life. 0: as often as it likes")
	for number in def.phases.size() + 1 if def.phases else 0:
		_phase_tick(box, now, number, "In \"%s\"" % ("Start" if number == 0 else def.phases[number - 1].name))


func _build_meanwhile(sides: Control, title: String, now: EnemyAttack) -> void:
	var box := side_section(sides, title)
	tick(box, now, "follows", "Turns to the player until it hits", "Off: whoever steps aside is safe")
	percent_row(box, now, "walks", "Walks at", "% speed", "While it gets ready and hits. 0: it stands still", 110, 300)


func _build_then(sides: Control, title: String, now: EnemyAttack) -> void:
	if def.attacks.size() < 2:
		return
	var box := side_section(sides, title, now.then != "")
	var names: Array[Dictionary] = [{"key": "", "title": "Nothing", "group": ""}]
	for other: EnemyAttack in def.attacks:
		if other:
			names.append({"key": other.name, "title": other.name, "group": ""})
	box.add_child(picker(names, now.then, func(to: String) -> void:
		remember()
		now.then = to
		changed(true)))
	if now.then:
		percent_row(box, now, "then_chance", "in", "% of the time")
		label(box, "The next one begins at once, without standing still in between. With a weight of 0 it never comes on its own.", "dim")


func _build_attack_look(sides: Control, title: String, now: EnemyAttack) -> void:
	var box := side_section(sides, title, false)
	var pictures := HFlowContainer.new()
	box.add_child(pictures)
	picture_of(pictures, now, "ready_picture", "Gets ready")
	picture_of(pictures, now, "hit_picture", "Hits")
	if now.does() == EnemyAttack.Kind.SHOT:
		picture_of(pictures, now, "shot_picture", "The shot")
	sound_of(box, now)
	own_color_row(box, "Warning", now, "color", now.warning_color(), "The color on the floor; the usual one belongs to the kind of attack")


## A color that is usually left to something else.
func own_color_row(parent: Control, title: String, target: Resource, key: String, usual: Color, tip := "") -> void:
	var row := HBoxContainer.new()
	var own := CheckBox.new()
	own.text = "own color"
	own.button_pressed = target.get(key).a > 0.0
	own.toggled.connect(func(on: bool) -> void:
		remember()
		target.set(key, Color(usual, 1.0) if on else Color(0, 0, 0, 0))
		changed(true))
	row.add_child(own)
	if own.button_pressed:
		var pick := ColorPickerButton.new()
		pick.color = target.get(key)
		pick.custom_minimum_size = Vector2(50, 26) * unit
		pick.popup_closed.connect(func() -> void:
			remember()
			target.set(key, pick.color)
			changed(true))
		row.add_child(pick)
	choice_row(parent, title, row, tip)


func _shape_rows(box: Control, now: EnemyAttack) -> void:
	match now.does():
		EnemyAttack.Kind.DASH:
			numbers_row(box, now, "reach", 10, 2000, 1, "Goes", "px")
		EnemyAttack.Kind.SHOT:
			numbers_row(box, now, "shots", 1, 36, 1, "Shots", "at once", "", true)
			if now.shots > 1:
				numbers_row(box, now, "angle", 0, 360, 1, "Spread", "°", "360: in all directions")
			numbers_row(box, now, "bursts", 1, 60, 1, "Again", "times", "One after the other", true)
			if now.bursts > 1:
				numbers_row(box, now, "burst_gap", 0.03, 5, 0.01, "every", "s")
				numbers_row(box, now, "burst_turn", -180, 180, 1, "and turned by", "°", "A ring that turns becomes a spiral")
			numbers_row(box, now, "shot_speed", 20, 2000, 1, "Speed", "px/s")
			numbers_row(box, now, "shot_size", 2, 60, 1, "Half width", "px")
			numbers_row(box, now, "reach", 10, 4000, 1, "Flies", "px")
			numbers_row(box, now, "homing", 0, 720, 5, "Follows you", "°/s", "How fast it turns to the player. 0: flies straight")
			numbers_row(box, now, "bounces", 0, 50, 1, "Bounces off", "walls")
			numbers_row(box, now, "blast", 0, 500, 5, "Explodes", "px", "Hurts whoever is this close to where it ends")
		EnemyAttack.Kind.GROUND:
			numbers_row(box, now, "shots", 1, 40, 1, "Places", "", "The first one is under the player")
			numbers_row(box, now, "mark_size", 8, 500, 1, "Each reaches", "px")
			numbers_row(box, now, "mark_spread", 0, 1000, 5, "Spread", "px", "How far from the player")
			numbers_row(box, now, "mark_time", 0.1, 10, 0.05, "Shown", "s before", "The time to get away")
			numbers_row(box, now, "mark_stays", 0, 60, 0.5, "Keeps hurting", "s", "How often it hurts meanwhile: Definitions > Numbers")
		EnemyAttack.Kind.BEAM:
			numbers_row(box, now, "reach", 10, 2000, 1, "Reaches", "px")
			numbers_row(box, now, "shot_size", 2, 100, 1, "Half width", "px")
			numbers_row(box, now, "burst_turn", 0, 720, 5, "Turns to you", "°/s", "While it hits. 0: it stays where it began")
			numbers_row(box, now, "again", 0, 10, 0.1, "Hits again", "s later", "As long as the player stands in it. 0: only once")
		EnemyAttack.Kind.HEAL:
			numbers_row(box, now, "reach", 10, 2000, 1, "Friends within", "px")
		EnemyAttack.Kind.BLINK:
			numbers_row(box, now, "reach", 10, 1000, 1, "Appears", "px away", "Behind the player, if there is room")
			label(box, "It hurts nobody. Let another attack follow it.", "dim")
		_:
			numbers_row(box, now, "reach", 10, 2000, 1, "Reaches", "px")
			if now.does() == EnemyAttack.Kind.SWING:
				numbers_row(box, now, "angle", 5, 360, 1, "Width", "°")
			if now.does() != EnemyAttack.Kind.JUMP:
				numbers_row(box, now, "again", 0, 10, 0.1, "Hits again", "s later", "As long as it hits: for whirls. 0: only once")


## Does the attack belong to this phase?
func _phase_tick(parent: Control, of: EnemyAttack, number: int, text: String) -> void:
	var made := CheckBox.new()
	made.text = text
	made.button_pressed = of.is_in_phase(number)
	made.toggled.connect(func(on: bool) -> void:
		remember()
		var all := range(def.phases.size() + 1)
		var now := all.filter(func(one: int) -> bool: return of.is_in_phase(one) if one != number else on)
		# In all of them: nothing needs to be written down. In none: a phase that does not exist.
		of.phases = PackedInt32Array([] if now.size() == all.size() else now if now else [-1])
		changed())
	parent.add_child(made)


# --- Phases -------------------------------------------------------------------


func _build_phases() -> void:
	var page := VBoxContainer.new()
	page.name = "Phases"
	pages.add_child(page)
	label(page, "Its health from full to empty. Drag an edge; click a phase to change it.", "dim")
	_phase_bar = PhaseBar.new()
	_phase_bar.unit = unit
	_phase_bar.custom_minimum_size.y = 66 * unit
	_phase_bar.picked.connect(func(number: int) -> void:
		_phase = number
		_build_phase_form.call_deferred())
	_phase_bar.move_started.connect(remember)
	_phase_bar.below_changed.connect(func(number: int, to: float) -> void:
		def.phases[number - 1].below = to
		changed())
	_phase_bar.move_ended.connect(changed.bind(true))
	page.add_child(_phase_bar)
	var sides := flow(scroll_box(page))
	sides.add_theme_constant_override("h_separation", roundi(14 * unit))
	_phase_form = VBoxContainer.new()
	_phase_form.custom_minimum_size.x = 290 * unit
	_phase_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side := VBoxContainer.new()
	sides.add_child(side)
	sides.add_child(_phase_form)
	label(side, "Which attack comes when", "title")
	_phase_grid = GridContainer.new()
	_phase_grid.add_theme_constant_override("h_separation", roundi(14 * unit))
	# With many phases it is moved sideways.
	side.custom_minimum_size.x = 250 * unit
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sideways(side).add_child(_phase_grid)


## start: key of EnemyLists.PHASE_STARTS; "" for a plain one.
func add_phase(start := "") -> void:
	remember()
	if start:
		Recipes.add_phases(def, [start])
	else:
		var made := EnemyPhase.new()
		if def.phases:
			made.below = maxf(snappedf(def.phases.back().below / 2.0, 0.05), 0.05)
			made.name = "Phase %d" % (def.phases.size() + 2)
		def.phases.append(made)
	_phase = def.phases.size()
	changed(true)


func _build_phase_form() -> void:
	clear(_phase_form)
	clear(_phase_grid)
	if def == null:
		return
	_phase = clampi(_phase, 0, def.phases.size())
	_phase_bar.chosen = _phase
	_phase_bar.queue_redraw()
	var row := HFlowContainer.new()
	_phase_form.add_child(row)
	button(row, "+ Phase", add_phase, "It begins at half of the health of the last one")
	starts_menu(row, "Or one of these ▾", EnemyLists.PHASE_STARTS, Callable(), add_phase)
	if _phase == 0:
		label(_phase_form, "It begins like this, with the numbers of the page Edit." if def.phases else "It is the same from beginning to end. A phase makes it faster, angrier, or gives it other attacks once it has lost some health.", "dim")
	else:
		_phase_rows(def.phases[_phase - 1])
	_fill_phase_grid()


func _phase_rows(now: EnemyPhase) -> void:
	var head := HFlowContainer.new()
	_phase_form.add_child(head)
	var title := line(now, "name", "Name of the phase")
	title.custom_minimum_size.x = 130 * unit
	head.add_child(title)
	button(head, "Copy", func() -> void:
		remember()
		var copy := now.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as EnemyPhase
		copy.below = maxf(snappedf(now.below / 2.0, 0.05), 0.05)
		copy.name = now.name + " 2"
		_make_room(_phase)
		def.phases.insert(_phase, copy)
		_phase += 1
		changed(true))
	button(head, "☆ Keep as a start...", func() -> void: keep_as_start(now, EnemyLists.PHASE_STARTS, now.name), "New phases can then begin like this one, also in the Enemy Maker")
	button(head, "Remove", _remove_phase).modulate = Color(1, 0.6, 0.55)
	form(_phase_form, now, {
		"numbers": ["From then on", func(box: Control, words: String) -> void:
			label(box, words, "title")
			percent_row(box, now, "below", "Begins at", "% health")
			percent_row(box, now, "speed", "Walks at", "% speed", "", 110, 500)
			percent_row(box, now, "tempo", "Attacks at", "% speed", "All times of its attacks are shorter", 110, 500)
			percent_row(box, now, "damage", "Does", "% damage", "", 110, 1000)
			percent_row(box, now, "takes", "Takes", "% damage", "", 110, 1000)
			choice_row(box, "It comes", record_picker(EnemyLists.WALKS, now.walks, func(to: String) -> void:
				remember()
				now.walks = to
				changed(true), "as before"))
			var other := CheckBox.new()
			other.text = "Another shield"
			other.tooltip_text = "Otherwise its shield stays as it was"
			other.button_pressed = now.shield >= 0.0
			other.toggled.connect(func(on: bool) -> void:
				remember()
				now.shield = 90.0 if on else -1.0
				changed(true))
			box.add_child(other)
			if now.shield >= 0.0:
				numbers_row(box, now, "shield", 0, 360, 5, "Shield", "°", "0: it drops its shield")],
		"begins": ["When it begins", func(box: Control, words: String) -> void:
			label(box, words, "title")
			numbers_row(box, now, "change_time", 0, 20, 0.1, "Stands still", "s", "Nothing can hurt it meanwhile")
			box.add_child(line(now, "text", "What the player reads"))
			powers_box(box, now.begins, [], true, "+ Something happens")],
		"look": ["Picture and sound", func(box: Control, words: String) -> void:
			label(box, words, "title")
			var row := HFlowContainer.new()
			box.add_child(row)
			picture_of(row, now, "picture", "From then on")
			var colors := VBoxContainer.new()
			colors.custom_minimum_size.x = 200 * unit
			row.add_child(colors)
			var pick := ColorPickerButton.new()
			pick.color = now.tint
			pick.custom_minimum_size = Vector2(50, 26) * unit
			pick.popup_closed.connect(func() -> void:
				if pick.color != now.tint:
					remember()
					now.tint = pick.color
					changed())
			choice_row(colors, "Colored", pick, "Its picture gets this color. White: as it is")
			own_color_row(colors, "In the bar", now, "color", _phase_bar.color_of(_phase), "Also the flash when it begins")
			sound_of(box, now)],
	})


## The numbers of the phases after this one move up; the new one has the attacks of the one before.
func _make_room(after: int) -> void:
	for one: EnemyAttack in def.attacks:
		if one and one.phases:
			var numbers := Array(one.phases).map(func(number: int) -> int: return number + 1 if number > after else number)
			if after in numbers:
				numbers.append(after + 1)
			numbers.sort()
			one.phases = PackedInt32Array(numbers)


func _remove_phase() -> void:
	remember()
	def.phases.remove_at(_phase - 1)
	# The numbers of the later ones move down.
	for one: EnemyAttack in def.attacks:
		if one and one.phases:
			var left := Array(one.phases).filter(func(number: int) -> bool: return number != _phase)
			one.phases = PackedInt32Array(left.map(func(number: int) -> int: return number - 1 if number > _phase else number))
	_phase = 0
	changed(true)


func _fill_phase_grid() -> void:
	_phase_grid.columns = def.phases.size() + 2
	_phase_grid.add_child(caption(""))
	for number in def.phases.size() + 1:
		_phase_grid.add_child(caption("Start" if number == 0 else def.phases[number - 1].name))
	for one: EnemyAttack in def.attacks:
		if one:
			_phase_grid.add_child(caption(one.name))
			for number in def.phases.size() + 1:
				_phase_tick(_phase_grid, one, number, "")


# --- Powers and protection ----------------------------------------------------


func _build_powers() -> void:
	clear(_powers)
	if def == null:
		return
	label(_powers, "What happens", "title")
	powers_box(_powers, def.powers, BattleLists.offered(BattleLists.MOMENTS, "enemies"), true)
	label(_powers, "Damage it takes", "title")
	var about := flow(_powers)
	label(about, "100%: as usual, 200%: its weak spot, 0%: nothing.", "dim").custom_minimum_size.x = 300 * unit
	button(about, "Change the kinds of damage...", open_definitions.bind(BattleLists.DAMAGE["file"]))
	shares_box(_powers, def, "takes", 1.0, 5.0)
	if def.family and (MadeLists.value(EnemyLists.FAMILIES, def.family, "weak") or MadeLists.value(EnemyLists.FAMILIES, def.family, "strong")):
		label(_powers, "Where 100% stands, its family \"%s\" counts." % MadeLists.title(EnemyLists.FAMILIES, def.family), "dim")
	label(_powers, "Never gets", "title")
	immune_box(_powers, def)
	label(_powers, "Shield", "title")
	numbers_row(_powers, def, "shield", 0, 360, 5, "Width", "°", "In front of it; down while it hits and stands still. 0: none")
	percent_row(_powers, def, "shield_lets", "Lets through", "% damage")


# --- Trying it ----------------------------------------------------------------


func _build_trial() -> void:
	_play = TryPage.new()
	_play.name = "Try it"
	pages.add_child(_play)
	_play.build(self, unit)
	_play.restart_wanted.connect(_forget_trial)
	_play.game_wanted.connect(try_in_game)
	var more := VBoxContainer.new()
	_play.add_child(more)
	_play.move_child(more, 1)
	_others_row = HFlowContainer.new()
	more.add_child(_others_row)
	_outfit_row = HFlowContainer.new()
	section(more, "What the player wears", false).add_child(_outfit_row)
	_results = scroll_box(_play)
	_results.add_theme_constant_override("separation", 0)
	_show_results()


## Other enemies that fight along.
func _fill_others() -> void:
	clear(_others_row)
	_play.others = _play.others.filter(func(foe: EnemyDef) -> bool: return foe and FileAccess.file_exists(foe.resource_path))
	_others_row.add_child(caption("Together with:"))
	for at in _play.others.size():
		var foe: EnemyDef = _play.others[at]
		var chip := button(_others_row, foe.name + "  ×", func() -> void:
			_play.others.remove_at(at)
			_fill_others.call_deferred()
			_forget_trial(), "Take it away")
		chip.icon = foe.picture
		chip.add_theme_constant_override("icon_max_width", roundi(20 * unit))
		plain_icon(chip)
	var things: Array[Dictionary] = [{"key": "", "title": "+ Another enemy...", "group": ""}]
	for key in keys():
		things.append({"key": key, "title": read(key).name, "group": "", "icon": read(key).picture})
	var pick := picker(things, "", func(key: String) -> void:
		if key:
			_play.others.append(read(key))
			_fill_others.call_deferred()
			_forget_trial())
	pick.size_flags_horizontal = Control.SIZE_FILL
	pick.custom_minimum_size.x = 170 * unit
	_others_row.add_child(pick)


## The fight begins anew with the changed enemy.
func _forget_trial() -> void:
	_score.clear()
	_is_scoring = false
	_show_results()
	_play.arena.trial = null
	if _play.arena.is_visible_in_tree():
		restart()


## The player has the numbers of game/values.gd, as changed in game/values.tscn, and wears what was chosen.
func player_numbers() -> Dictionary:
	return GearRules.numbers(plain_numbers, outfit_items(_items))


func restart() -> void:
	if def:
		read_plain()
		_play.start(def, player_numbers())


## Lets every kind of player fight it many times; a few fights per frame, so that the editor does not stop.
func fight_many() -> void:
	_score.clear()
	read_plain()
	_with = player_numbers()
	for player: String in Trial.alone():
		_score[player] = {"fights": 0, "won": 0, "lost": 0.0, "time": 0.0, "damage_by": {}, "used": {}, "landed": {}}
	_is_scoring = def != null
	_show_results()


func _score_some() -> void:
	var until := Time.get_ticks_msec() + 12
	for player: String in _score:
		var sum: Dictionary = _score[player]
		while sum["fights"] < Trial.rule("fights"):
			var one := Trial.play(_play.foes(def), player, _with)
			sum["fights"] += 1
			sum["won"] += int(one["won"])
			sum["lost"] += one["lost"]
			sum["time"] += one["time"]
			for about: String in ["damage_by", "used", "landed"]:
				for what: String in one[about]:
					sum[about][what] = sum[about].get(what, 0) + one[about][what]
			if Time.get_ticks_msec() > until:
				_show_results()
				return
	_is_scoring = false
	_show_results()


func _show_results() -> void:
	clear(_results)
	# Without results the fight has all the room.
	var scroll: Control = _results.get_parent()
	scroll.custom_minimum_size.y = 36 * unit
	scroll.size_flags_vertical = Control.SIZE_FILL if _score.is_empty() else Control.SIZE_EXPAND_FILL
	if _score.is_empty():
		var row := HFlowContainer.new()
		_results.add_child(row)
		var often: int = Trial.rule("fights")
		button(row, "Fight %d times" % often, fight_many, "Every kind of player fights it on their own, each %d times" % often)
		button(row, "Change the players...", open_definitions.bind(EnemyLists.PLAYERS["file"]))
		return
	var health := maxf(_with["max_health"], 1.0)
	for player: String in _score:
		var sum: Dictionary = _score[player]
		if sum["fights"]:
			label(_results, "%s: wins %d of %d, loses %.1f of %d health, %.0f s." % [MadeLists.title(EnemyLists.PLAYERS, player), sum["won"], sum["fights"], sum["lost"] / sum["fights"], roundi(health), sum["time"] / sum["fights"]])
	_show_attack_table()


## What each attack did: how often it came in a fight, how often it hit, how much of the damage was its own.
func _show_attack_table() -> void:
	var sums := {"damage_by": {}, "used": {}, "landed": {}}
	var fights := 0
	var whole := 0.0
	for player: String in _score:
		fights += _score[player]["fights"]
		for about: String in sums:
			for what: String in _score[player][about]:
				sums[about][what] = sums[about].get(what, 0) + _score[player][about][what]
	for what: String in sums["damage_by"]:
		whole += sums["damage_by"][what]
	if fights == 0:
		return
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", roundi(12 * unit))
	sideways(_results).add_child(table)
	for title: String in ["", "In a fight", "Hits", "Of all damage"]:
		var head := caption(title)
		head.modulate = Color(1, 1, 1, 0.65)
		table.add_child(head)
	var names := []
	for one: EnemyAttack in def.attacks:
		if one:
			names.append(one.name)
	for what: String in sums["used"].keys() + sums["damage_by"].keys():
		if not names.has(what):
			names.append(what)
	for what: String in names:
		var often: float = sums["used"].get(what, 0)
		var head := caption(what)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.custom_minimum_size.x = 105 * unit
		table.add_child(head)
		var came := caption("%.1f times" % (often / fights) if often else "never" if def.attack_named(what) else "")
		if often == 0 and def.attack_named(what) and not _is_scoring:
			came.modulate = Color(1, 0.8, 0.4)
		table.add_child(came)
		table.add_child(caption("%d%%" % roundi(sums["landed"].get(what, 0) / often * 100.0) if often else ""))
		table.add_child(caption("%d%%" % roundi(sums["damage_by"].get(what, 0) / whole * 100.0) if whole else ""))


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
	elif def:
		play_with("TRY_ENEMY", def.id(), scene)
