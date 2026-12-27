@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The "Enemies" screen. On the left: strength, movement, what it leaves behind. Attacks: how long each part takes
## and what it hits. Phases: how it changes when it loses health. Powers: what happens when it dies or is hurt,
## and what it is weak against. Try it: fight it yourself, or let players of different skill fight it 100 times.
## Every enemy is one file in res://enemies/; changes are saved right away.

const Bar = preload("attack_bar.gd")
const Shape = preload("attack_shape.gd")
const PhaseBar = preload("phase_bar.gd")
const TryPage = preload("res://addons/battle_rows/try_page.gd")
const Trial = preload("res://mechanics/enemies/trial_fight.gd")
const FIGHTS := 100
const SKILLS := [Trial.Skill.BEGINNER, Trial.Skill.AVERAGE, Trial.Skill.GOOD]
## What an attack begins with: name, and what is different from a plain one.
const NEW_ATTACKS := {
	"Swing": {"kind": EnemyAttack.Kind.SWING, "reach": 75.0, "to_distance": 70.0, "angle": 110.0},
	"All around": {"kind": EnemyAttack.Kind.CIRCLE, "reach": 95.0, "to_distance": 85.0, "ready_time": 0.7, "push": 60.0},
	"Dash": {"kind": EnemyAttack.Kind.DASH, "reach": 170.0, "to_distance": 180.0, "from_distance": 40.0, "hit_time": 0.35, "recover_time": 0.7, "rest_time": 2.0},
	"Shot": {"kind": EnemyAttack.Kind.SHOT, "reach": 450.0, "to_distance": 330.0, "from_distance": 50.0, "hit_time": 0.05, "angle": 0.0},
	"Three shots": {"kind": EnemyAttack.Kind.SHOT, "reach": 450.0, "to_distance": 330.0, "from_distance": 50.0, "hit_time": 0.05, "angle": 40.0, "shots": 3},
	"Ring of shots": {"kind": EnemyAttack.Kind.SHOT, "reach": 400.0, "to_distance": 300.0, "hit_time": 0.05, "angle": 360.0, "shots": 10, "ready_time": 0.8, "shot_speed": 180.0, "rest_time": 3.0},
	"Spiral of shots": {"kind": EnemyAttack.Kind.SHOT, "reach": 420.0, "to_distance": 320.0, "angle": 360.0, "shots": 4, "bursts": 12, "burst_gap": 0.12, "burst_turn": 14.0, "ready_time": 0.8, "shot_speed": 170.0, "rest_time": 4.0},
	"Quick volley": {"kind": EnemyAttack.Kind.SHOT, "reach": 450.0, "to_distance": 330.0, "angle": 0.0, "bursts": 4, "burst_gap": 0.14, "ready_time": 0.6, "rest_time": 2.5},
	"Shot that follows": {"kind": EnemyAttack.Kind.SHOT, "reach": 520.0, "to_distance": 340.0, "angle": 0.0, "hit_time": 0.05, "homing": 90.0, "shot_speed": 170.0, "rest_time": 2.0},
	"Exploding shot": {"kind": EnemyAttack.Kind.SHOT, "reach": 380.0, "to_distance": 320.0, "angle": 0.0, "hit_time": 0.05, "blast": 55.0, "shot_speed": 200.0, "shot_size": 11.0, "ready_time": 0.7, "rest_time": 2.5},
	"Jump": {"kind": EnemyAttack.Kind.JUMP, "reach": 70.0, "from_distance": 60.0, "to_distance": 260.0, "ready_time": 0.5, "hit_time": 0.6, "recover_time": 0.8, "rest_time": 3.0, "push": 60.0},
	"Burning floor": {"kind": EnemyAttack.Kind.GROUND, "to_distance": 340.0, "shots": 5, "ready_time": 0.6, "hit_time": 0.1, "rest_time": 5.0, "mark_time": 0.9, "mark_stays": 2.0},
	"Falling rocks": {"kind": EnemyAttack.Kind.GROUND, "to_distance": 500.0, "shots": 8, "ready_time": 0.6, "hit_time": 0.1, "rest_time": 5.0, "mark_time": 1.0, "mark_size": 38.0, "mark_spread": 180.0},
	"Call helpers": {"kind": EnemyAttack.Kind.SUMMON, "damage": 0, "to_distance": 400.0, "shots": 2, "most": 4, "ready_time": 0.9, "hit_time": 0.1, "rest_time": 8.0},
}

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
enum Tab { ATTACKS, PHASES, POWERS, TRY_IT }

var _tabs: TabContainer
var _facts: Label
var _warnings: VBoxContainer

# Attacks
var _attack_row: HFlowContainer
var _bar: Bar
var _shape: Shape
var _attack_form: VBoxContainer
var _new_attack: MenuButton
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
var _results: VBoxContainer
## Skill -> {fights, won, lost, time, damage_by, used, landed}
var _score := {}
var _is_scoring := false
var _with := {}


func folder() -> String:
	return EnemyDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is EnemyDef


func make_new(title: String) -> Resource:
	var made := EnemyDef.new()
	made.name = title
	return made


func _build(into: Control) -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(10 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 260 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New enemy"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_new_name)
	button(row, "Add", _create_typed)
	var halves := VSplitContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(halves)
	_list = scroll_box(halves)
	_form = scroll_box(halves)
	_list.get_parent().size_flags_stretch_ratio = 0.5
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 390 * unit
	split.add_child(right)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tabs)
	_build_attacks()
	_build_phases()
	var page := VBoxContainer.new()
	page.name = "Powers"
	_tabs.add_child(page)
	_powers = scroll_box(page)
	_build_trial()
	_tabs.tab_changed.connect(func(_tab: int) -> void:
		_build_page()
		if _play.arena.is_visible_in_tree() and _play.arena.trial == null:
			restart())
	_facts = label(right, "", "dim")
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	right.add_child(_warnings)


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


## Called by the Dungeon screen.
func open_enemy(key: String) -> void:
	select(key)


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	read_plain()
	_items = GearItem.everything()
	fit_outfit(_items)
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	_fill_list()
	_build_all()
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


## The fight begins anew with the changed enemy.
func _forget_trial() -> void:
	_score.clear()
	_is_scoring = false
	_show_results()
	_play.arena.trial = null
	if _play.arena.is_visible_in_tree():
		restart()


func _build_all() -> void:
	_build_form()
	_build_page()
	_show()


## The rows of the tab that is open; the others are built when they are opened.
func _build_page() -> void:
	match _tabs.current_tab:
		Tab.ATTACKS:
			_build_attack_form()
		Tab.PHASES:
			_build_phase_form()
		Tab.POWERS:
			_build_powers()
		Tab.TRY_IT:
			fill_outfit(_outfit_row, _items, _forget_trial)


func _show() -> void:
	clear(_warnings)
	_phase_bar.def = def
	_phase_bar.queue_redraw()
	fresh_power_words(_powers, true)
	fresh_power_words(_phase_form, true)
	_bar.attack = attack()
	_bar.queue_redraw()
	_shape.def = def
	_shape.attack = attack()
	_shape.colors = damage_kinds()
	_shape.queue_redraw()
	_facts.text = facts() if def else ""
	if def:
		for problem: String in def.problems():
			label(_warnings, "⚠ " + problem, "warning")


## The strength of the enemy next to that of the player.
func facts() -> String:
	var parts := PackedStringArray()
	var hits := ceili(def.health / maxf(float(Store.start_value("sword_damage", 1)) * def.takes_of(""), 0.01))
	parts.append("Falls after %d hit%s with the sword." % [hits, "" if hits == 1 else "s"])
	var most: int = def.touch_damage
	for it: EnemyAttack in def.attacks:
		if it:
			most = maxi(most, it.damage)
	for phase: EnemyPhase in def.phases:
		if phase:
			most = maxi(most, roundi(most * phase.damage))
	if most > 0:
		parts.append("The player falls after %d hits." % ceili(float(Store.start_value("health", 1)) / most))
	var walk := float(Store.start_value("walk_speed", 1))
	parts.append("Nobody can run away from it." if def.speed > walk else "It walks at %d%% of the player's speed." % roundi(def.speed / maxf(walk, 1.0) * 100.0))
	var now := attack()
	if now and now.kind in [EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE]:
		var needs := maxf(now.reach - def.body, 0.0) / maxf(walk, 1.0)
		parts.append("%s: walking out of it takes up to %.1f s, the player has %.1f s." % [now.name, needs, now.ready_time])
	return " ".join(parts)


func _delete_note(key: String) -> String:
	var where := PackedStringArray()
	var rooms := DungeonRoom.all()
	for room in rooms:
		if rooms[room].things.any(func(thing: DungeonThing) -> bool: return thing and thing.kind == DungeonThing.Kind.ENEMY and thing.enemy == key):
			where.append(rooms[room].name)
	return "It stands in these rooms: %s." % ", ".join(where) if where else ""


func _fill_list() -> void:
	clear(_list)
	for key in keys():
		var foe: EnemyDef = read(key)
		var item := button(_list, foe.name, select.bind(key))
		item.icon = foe.picture
		item.add_theme_constant_override("icon_max_width", roundi(28 * unit))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = foe == def
		plain_icon(item)


# --- The enemy itself ---------------------------------------------------------


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first enemy above.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(picture_slot("picture", 72.0))
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(beside)
	beside.add_child(line(def, "name", "Name"))
	beside.add_child(_tick("is_boss", "Boss", "Its health is shown large at the top of the screen"))
	_number(def, "tall", 8, 400, 1, "Height", "px")
	_number(def, "body", 4, 120, 1, "Half width", "px", "The part of it that can be hit; the white circle on the right")
	label(_form, "Strength", "title")
	_number(def, "health", 1, 1000, 1, "Health")
	_number(def, "touch_damage", 0, 100, 1, "Touching it", "damage", "Damage when the player runs into it")
	choice_row(_form, "It also gives", effect_picker(def, "touch_effect"))
	_number(def, "pushed", 0, 2, 0.05, "Pushed back", "×", "1: as usual, 0: the sword does not move it")
	_number(def, "stunned", 0, 2, 0.05, "A hit stops it", "s", "0: nothing interrupts it")
	label(_form, "Until it sees you", "title")
	choice_row(_form, "It", choice(def, "before", EnemyDef.BEFORE_NAMES, true))
	if def.before == EnemyDef.Before.HIDES:
		_number(def, "hidden_until", 10, 1000, 5, "Comes out at", "px", "When the player is this close")
		picture_of(_form, def, "hidden_picture", "Hidden", 48)
	_number(def, "sight", 0, 2000, 1, "Sees up to", "px")
	_number(def, "calls", 0, 2000, 5, "Wakes others", "px", "When it notices the player, others this close notice, too. 0: nobody")
	_number(def, "gives_up_after", 0, 60, 0.5, "Gives up after", "s", "Seconds without seeing the player")
	label(_form, "Then", "title")
	choice_row(_form, "It walks", choice(def, "walks", EnemyDef.WALKS_NAMES))
	_number(def, "speed", 0, 600, 1, "Speed", "px/s")
	_number(def, "keeps_distance", 0, 1000, 1, "Keeps distance", "px", "0: comes as close as it can. For those who shoot.")
	percent_row(_form, def, "flees_below", "Flees below", "% health", "0: never")
	_form.add_child(_tick("flies", "Flies over pits and spikes"))
	label(_form, "Leaves behind", "title")
	var coins := HBoxContainer.new()
	_form.add_child(coins)
	coins.add_child(number(def, "coins_from", 0, 1000, 1, "Coins", "", 60))
	coins.add_child(number(def, "coins_to", 0, 1000, 1, "to"))
	percent_row(_form, def, "heart_chance", "A heart", "% of the time")
	_build_drops()


## Items it may leave behind; made in the Items screen.
func _build_drops() -> void:
	var things: Array[Dictionary] = []
	var items := BagItem.all()
	for key in items:
		things.append({"key": key, "title": items[key].name, "group": "", "icon": items[key].icon})
	for drop: ItemDrop in def.drops:
		if drop == null:
			continue
		var row := HBoxContainer.new()
		_form.add_child(row)
		row.add_child(picker(things, drop.item, func(key: String) -> void:
			remember()
			drop.item = key
			changed()))
		row.add_child(number_box(drop.chance * 100.0, 1, 100, 1, func(to: float) -> void:
			remember()
			drop.chance = clampf(to / 100.0, 0.0, 1.0)
			changed()))
		row.add_child(caption("%"))
		button(row, "×", func() -> void:
			remember()
			def.drops.erase(drop)
			changed(true), "Remove")
	button(_form, "+ Item", func() -> void:
		remember()
		var made := ItemDrop.new()
		made.item = things[0]["key"] if things else ""
		def.drops.append(made)
		changed(true), "It may leave this item behind" if things else "Make items in the Items screen first").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _number(target: Resource, key: String, low: float, high: float, step: float, before: String, after := "", tip := "", parent: Control = null) -> void:
	var row := number(target, key, low, high, step, before, after, 110)
	row.tooltip_text = tip
	for child: Control in row.get_children():
		child.tooltip_text = tip
	(parent if parent else _form).add_child(row)


func _tick(key: String, text: String, tip := "", target: Resource = null) -> CheckBox:
	var of := target if target else def
	var made := CheckBox.new()
	made.text = text
	made.tooltip_text = tip
	made.button_pressed = of.get(key)
	made.toggled.connect(func(on: bool) -> void:
		remember()
		of.set(key, on)
		changed())
	return made


# --- Attacks ------------------------------------------------------------------


func _build_attacks() -> void:
	var page := VBoxContainer.new()
	page.name = "Attacks"
	_tabs.add_child(page)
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
	_attack_form.get_parent().size_flags_stretch_ratio = 1.25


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
	match attack().kind:
		EnemyAttack.Kind.SHOT:
			return attack().hit_length() + minf(attack().reach / maxf(attack().shot_speed, 1.0), 1.6)
		EnemyAttack.Kind.GROUND:
			return attack().mark_time + maxf(attack().mark_stays, 0.2)
	return 0.0


func add_attack(kind: String) -> void:
	if def == null:
		return
	remember()
	var made := EnemyAttack.new()
	made.name = kind
	for key: String in NEW_ATTACKS[kind]:
		made.set(key, NEW_ATTACKS[kind][key])
	if made.kind == EnemyAttack.Kind.SUMMON:
		# The first one that is not itself.
		for key in keys():
			if key != def.id() and made.enemy == "":
				made.enemy = key
	def.attacks.append(made)
	_attack = def.attacks.size() - 1
	_now = 0.0
	changed(true)


func pick_attack(at: int) -> void:
	_attack = at
	_now = 0.0
	_build_attack_form.call_deferred()
	_show()


func _build_attack_form() -> void:
	clear(_attack_row)
	clear(_attack_form)
	if def == null:
		return
	_attack = clampi(_attack, 0, maxi(def.attacks.size() - 1, 0))
	for i in def.attacks.size():
		if def.attacks[i]:
			var item := button(_attack_row, def.attacks[i].name, pick_attack.bind(i))
			item.toggle_mode = true
			item.button_pressed = i == _attack
	_new_attack = MenuButton.new()
	_new_attack.text = "+ Attack"
	_new_attack.flat = false
	for kind: String in NEW_ATTACKS:
		_new_attack.get_popup().add_item(kind)
	_new_attack.get_popup().index_pressed.connect(func(at: int) -> void: add_attack(NEW_ATTACKS.keys()[at]))
	_attack_row.add_child(_new_attack)
	var now := attack()
	if now == null:
		label(_attack_form, "It has no attack yet; it only hurts when it is touched." if def.touch_damage else "It has no attack yet.", "dim")
		return
	var top := flow(_attack_form)
	var title := line(now, "name", "Name of the attack")
	title.custom_minimum_size.x = 130 * unit
	top.add_child(title)
	top.add_child(options(EnemyAttack.KIND_NAMES, now.kind, func(to: int) -> void:
		remember()
		now.kind = to
		changed(true)))
	button(top, "Copy", func() -> void:
		remember()
		var copy := now.duplicate() as EnemyAttack
		copy.name = now.name + " 2"
		def.attacks.insert(_attack + 1, copy)
		_attack += 1
		changed(true))
	button(top, "Remove", func() -> void:
		remember()
		def.attacks.erase(now)
		changed(true))
	var sides := flow(_attack_form)
	var box: VBoxContainer
	if now.kind == EnemyAttack.Kind.SUMMON:
		box = side_section(sides, "Who comes")
		choice_row(box, "Enemy", enemy_picker(now, "enemy"))
		_number(now, "shots", 1, 24, 1, "How many", "", "", box)
		_number(now, "most", 1, 60, 1, "Not more than", "at once", "", box)
	else:
		box = side_section(sides, "Hit")
		_number(now, "damage", 0, 100, 1, "Damage", "", "", box)
		choice_row(box, "Kind", kind_picker(now, "damage_kind"))
		_number(now, "push", 0, 500, 1, "Pushes back", "px", "", box)
		choice_row(box, "Gives", effect_picker(now, "effect"))
		if now.effect:
			percent_row(box, now, "effect_chance", "in")
		box = side_section(sides, "Shape")
		_shape_rows(box, now)
	box = side_section(sides, "When")
	label(box, "The player is", "dim")
	var row := HFlowContainer.new()
	box.add_child(row)
	row.add_child(number(now, "from_distance", 0, 2000, 1))
	row.add_child(number(now, "to_distance", 0, 2000, 1, "to", "px away"))
	if def.attacks.size() > 1:
		_number(now, "weight", 0, 10, 0.1, "Picked", "×", "Compared with its other attacks: 2 is picked twice as often as 1. 0: only when another one is followed by it", box)
	box.add_child(_tick("follows", "Turns to the player until it hits", "Off: whoever steps aside is safe", now))
	for number in def.phases.size() + 1 if def.phases else 0:
		_phase_tick(box, now, number, "In \"%s\"" % ("Start" if number == 0 else def.phases[number - 1].name))
	if def.attacks.size() > 1:
		box = side_section(sides, "Followed by", now.then != "")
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
	box = side_section(sides, "Pictures and sound", false)
	var pictures := HFlowContainer.new()
	box.add_child(pictures)
	picture_of(pictures, now, "ready_picture", "Gets ready")
	picture_of(pictures, now, "hit_picture", "Hits")
	if now.kind == EnemyAttack.Kind.SHOT:
		picture_of(pictures, now, "shot_picture", "The shot")
	sound_of(box, now)


func _shape_rows(box: Control, now: EnemyAttack) -> void:
	match now.kind:
		EnemyAttack.Kind.DASH:
			_number(now, "reach", 10, 2000, 1, "Goes", "px", "", box)
		EnemyAttack.Kind.SHOT:
			var count := number(now, "shots", 1, 36, 1, "Shots", "at once", 110)
			(count.get_child(1) as SpinBox).value_changed.connect(func(_to: float) -> void: _build_attack_form.call_deferred())
			box.add_child(count)
			if now.shots > 1:
				_number(now, "angle", 0, 360, 1, "Spread", "°", "360: in all directions", box)
			number_row(box, now, "bursts", 1, 60, 1, "Again", "times", "One after the other", true)
			if now.bursts > 1:
				_number(now, "burst_gap", 0.03, 5, 0.01, "every", "s", "", box)
				_number(now, "burst_turn", -180, 180, 1, "and turned by", "°", "A ring that turns becomes a spiral", box)
			_number(now, "shot_speed", 20, 2000, 1, "Speed", "px/s", "", box)
			_number(now, "shot_size", 2, 60, 1, "Half width", "px", "", box)
			_number(now, "reach", 10, 4000, 1, "Flies", "px", "", box)
			_number(now, "homing", 0, 720, 5, "Follows you", "°/s", "How fast it turns to the player. 0: flies straight", box)
			_number(now, "bounces", 0, 50, 1, "Bounces off", "walls", "", box)
			_number(now, "blast", 0, 500, 5, "Explodes", "px", "Hurts whoever is this close to where it ends", box)
		EnemyAttack.Kind.GROUND:
			_number(now, "shots", 1, 40, 1, "Places", "", "The first one is under the player", box)
			_number(now, "mark_size", 8, 500, 1, "Each reaches", "px", "", box)
			_number(now, "mark_spread", 0, 1000, 5, "Spread", "px", "How far from the player", box)
			_number(now, "mark_time", 0.1, 10, 0.05, "Shown", "s before", "The time to get away", box)
			_number(now, "mark_stays", 0, 60, 0.5, "Keeps hurting", "s", "Every half second", box)
		_:
			_number(now, "reach", 10, 2000, 1, "Reaches", "px", "", box)
			if now.kind == EnemyAttack.Kind.SWING:
				_number(now, "angle", 5, 360, 1, "Width", "°", "", box)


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
	_tabs.add_child(page)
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
	side.add_child(_phase_grid)


func add_phase() -> void:
	remember()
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
	button(_phase_form, "+ Phase", add_phase, "It begins at half of the health of the last one").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if _phase == 0:
		label(_phase_form, "It begins like this, with the numbers on the left." if def.phases else "It is the same from beginning to end. A phase makes it faster, angrier, or gives it other attacks once it has lost some health.", "dim")
	else:
		_phase_rows(def.phases[_phase - 1])
	_fill_phase_grid()


func _phase_rows(now: EnemyPhase) -> void:
	var head := HBoxContainer.new()
	_phase_form.add_child(head)
	head.add_child(line(now, "name", "Name of the phase"))
	button(head, "Remove", _remove_phase)
	percent_row(_phase_form, now, "below", "Begins at", "% health")
	percent_row(_phase_form, now, "speed", "Walks at", "% speed", "", 110, 500)
	percent_row(_phase_form, now, "tempo", "Attacks at", "% speed", "All times of its attacks are shorter", 110, 500)
	percent_row(_phase_form, now, "damage", "Does", "% damage", "", 110, 1000)
	percent_row(_phase_form, now, "takes", "Takes", "% damage", "", 110, 1000)
	label(_phase_form, "When it begins", "title")
	_number(now, "change_time", 0, 20, 0.1, "Stands still", "s", "Nothing can hurt it meanwhile", _phase_form)
	_phase_form.add_child(line(now, "text", "What the player reads"))
	powers_box(_phase_form, now.begins, [], true, "+ Something happens")
	label(_phase_form, "Picture and sound", "title")
	picture_of(_phase_form, now, "picture", "From then on")
	sound_of(_phase_form, now)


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
	powers_box(_powers, def.powers, FightPower.WHEN_ENEMY, true)
	label(_powers, "Damage it takes", "title")
	label(_powers, "100%: as usual, 200%: its weak spot, 0%: nothing.", "dim")
	shares_box(_powers, def, "takes", 1.0, 5.0)
	label(_powers, "Never gets", "title")
	immune_box(_powers, def)
	label(_powers, "Shield", "title")
	_number(def, "shield", 0, 360, 5, "Width", "°", "In front of it; down while it hits and stands still. 0: none", _powers)
	percent_row(_powers, def, "shield_lets", "Lets through", "% damage")


# --- Trying it ----------------------------------------------------------------


func _build_trial() -> void:
	_play = TryPage.new()
	_play.name = "Try it"
	_tabs.add_child(_play)
	_play.build(self, unit)
	_play.restart_wanted.connect(func() -> void:
		_forget_trial())
	_play.game_wanted.connect(try_in_game)
	var worn := VBoxContainer.new()
	_play.add_child(worn)
	_play.move_child(worn, 1)
	_outfit_row = HFlowContainer.new()
	section(worn, "What the player wears", false).add_child(_outfit_row)
	_results = scroll_box(_play)
	_results.add_theme_constant_override("separation", 0)
	_show_results()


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
	for skill: int in SKILLS:
		_score[skill] = {"fights": 0, "won": 0, "lost": 0.0, "time": 0.0, "damage_by": {}, "used": {}, "landed": {}}
	_is_scoring = def != null
	_show_results()


func _score_some() -> void:
	var until := Time.get_ticks_msec() + 12
	for skill: int in SKILLS:
		var sum: Dictionary = _score[skill]
		while sum["fights"] < FIGHTS:
			var one := Trial.play(_play.foes(def), skill, _with)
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
		button(_results, "Fight %d times" % FIGHTS, fight_many, "Three kinds of players fight it on their own, each %d times" % FIGHTS).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	var health := maxf(_with["max_health"], 1.0)
	for skill: int in SKILLS:
		var sum: Dictionary = _score[skill]
		if sum["fights"]:
			label(_results, "%s: wins %d of %d, loses %.1f of %d health, %.0f s." % [Trial.SKILL_NAMES[skill], sum["won"], sum["fights"], sum["lost"] / sum["fights"], roundi(health), sum["time"] / sum["fights"]])
	_show_attack_table()


## What each attack did: how often it came in a fight, how often it hit, how much of the damage was its own.
func _show_attack_table() -> void:
	var sums := {"damage_by": {}, "used": {}, "landed": {}}
	var fights := 0
	var whole := 0.0
	for skill: int in SKILLS:
		fights += _score[skill]["fights"]
		for about: String in sums:
			for what: String in _score[skill][about]:
				sums[about][what] = sums[about].get(what, 0) + _score[skill][about][what]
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
