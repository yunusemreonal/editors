@tool
extends "res://addons/value_rows/value_screen.gd"
## The "Enemies" screen. On the left: strength, movement, what it leaves behind. Attacks: how long each part takes
## and what it hits. Try it: fight it yourself, or let players of different skill fight it 100 times.
## Every enemy is one file in res://enemies/; changes are saved right away.

const Bar = preload("attack_bar.gd")
const Shape = preload("attack_shape.gd")
const Arena = preload("arena.gd")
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
}

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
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

# Trying it
var _arena: Arena
var _skill: OptionButton
var _how_many: SpinBox
var _last: Label
var _results: VBoxContainer
## Skill -> {fights, won, lost, time, damage_by}
var _score := {}
var _is_scoring := false
var _numbers := {}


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
	_list = _scroll(halves)
	_form = _scroll(halves)
	_list.get_parent().size_flags_stretch_ratio = 0.5
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_tabs)
	_build_attacks()
	_build_trial()
	_tabs.tab_changed.connect(func(_tab: int) -> void:
		if _arena.is_visible_in_tree() and _arena.trial == null:
			restart())
	_facts = label(right, "", "dim")
	_warnings = VBoxContainer.new()
	_warnings.add_theme_constant_override("separation", 0)
	right.add_child(_warnings)


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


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
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	_fill_list()
	_build_all()
	_forget_trial()


func select(key: String) -> void:
	_attack = 0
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
	_arena.trial = null
	if _arena.is_visible_in_tree():
		restart()


func _build_all() -> void:
	_build_form()
	_build_attack_form()
	_show()


func _show() -> void:
	clear(_warnings)
	_bar.attack = attack()
	_bar.queue_redraw()
	_shape.def = def
	_shape.attack = attack()
	_shape.queue_redraw()
	_facts.text = facts() if def else ""
	if def:
		for problem: String in def.problems():
			label(_warnings, "⚠ " + problem, "warning")


## The strength of the enemy next to that of the player.
func facts() -> String:
	var parts := PackedStringArray()
	var hits := ceili(def.health / maxf(float(Store.start_value("sword_damage", 1)), 1.0))
	parts.append("Falls after %d hit%s with the sword." % [hits, "" if hits == 1 else "s"])
	var most: int = def.touch_damage
	for it: EnemyAttack in def.attacks:
		if it:
			most = maxi(most, it.damage)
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
		_plain_icon(item)


## The editor paints the pictures of pressed buttons blue.
func _plain_icon(item: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		item.add_theme_color_override("icon_%s_color" % state, Color.WHITE)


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
	_number(def, "pushed", 0, 2, 0.05, "Pushed back", "×", "1: as usual, 0: the sword does not move it")
	_number(def, "stunned", 0, 2, 0.05, "A hit stops it", "s", "0: nothing interrupts it")
	label(_form, "Movement", "title")
	var before := HBoxContainer.new()
	_form.add_child(before)
	before.add_child(caption("Until it sees you", 110))
	before.add_child(options(["stands still", "walks around"], def.before, func(to: int) -> void:
		remember()
		def.before = to
		changed()))
	_number(def, "speed", 0, 600, 1, "Speed", "px/s")
	_number(def, "sight", 0, 2000, 1, "Sees up to", "px")
	_number(def, "gives_up_after", 0, 60, 0.5, "Gives up after", "s", "Seconds without seeing the player")
	_number(def, "keeps_distance", 0, 1000, 1, "Keeps distance", "px", "0: comes as close as it can. For those who shoot.")
	_form.add_child(_tick("flies", "Flies over pits and spikes"))
	label(_form, "Leaves behind", "title")
	var coins := HBoxContainer.new()
	_form.add_child(coins)
	coins.add_child(number(def, "coins_from", 0, 1000, 1, "Coins", "", 60))
	coins.add_child(number(def, "coins_to", 0, 1000, 1, "to"))
	_number(def, "heart_chance", 0, 1, 0.05, "Chance of a heart", "", "0.25: one time in four")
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
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(split)
	_shape = Shape.new()
	_shape.unit = unit
	_shape.custom_minimum_size = Vector2(200, 180) * unit
	_shape.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shape.move_started.connect(remember)
	_shape.shape_changed.connect(func(key: String, to: float) -> void:
		attack().set(key, to)
		changed())
	_shape.move_ended.connect(changed.bind(true))
	split.add_child(_shape)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 225 * unit
	split.add_child(side)
	_attack_form = _scroll(side)


func attack() -> EnemyAttack:
	return def.attacks[_attack] if def and _attack >= 0 and _attack < def.attacks.size() else null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _bar.is_visible_in_tree() and attack():
		_now += delta
		# A short pause before it begins again; a shot may fly for a while.
		if _now > attack().total_time() + 0.5:
			_now = 0.0
		_bar.now = minf(_now, attack().total_time())
		_shape.now = _now
		_bar.queue_redraw()
		_shape.queue_redraw()
	if _is_scoring:
		_score_some()


func add_attack(kind: String) -> void:
	if def == null:
		return
	remember()
	var made := EnemyAttack.new()
	made.name = kind
	for key: String in NEW_ATTACKS[kind]:
		made.set(key, NEW_ATTACKS[kind][key])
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
	_attack_form.add_child(line(now, "name", "Name of the attack"))
	_attack_form.add_child(options(EnemyAttack.KIND_NAMES, now.kind, func(to: int) -> void:
		remember()
		now.kind = to
		changed(true)))
	_number(now, "damage", 0, 100, 1, "Damage", "", "", _attack_form)
	_number(now, "push", 0, 500, 1, "Pushes back", "px", "", _attack_form)
	label(_attack_form, "Starts when the player is", "title")
	var row := HBoxContainer.new()
	_attack_form.add_child(row)
	row.add_child(number(now, "from_distance", 0, 2000, 1))
	row.add_child(number(now, "to_distance", 0, 2000, 1, "to", "px away"))
	if def.attacks.size() > 1:
		_number(now, "weight", 0, 10, 0.1, "Picked", "×", "Compared with its other attacks: 2 is picked twice as often as 1", _attack_form)
	_attack_form.add_child(_tick("follows", "Turns to the player until it hits", "Off: whoever steps aside is safe", now))
	label(_attack_form, "Shape", "title")
	match now.kind:
		EnemyAttack.Kind.DASH:
			_number(now, "reach", 10, 2000, 1, "Goes", "px", "", _attack_form)
		EnemyAttack.Kind.SHOT:
			_number(now, "shots", 1, 24, 1, "Shots", "", "", _attack_form)
			if now.shots > 1:
				_number(now, "angle", 0, 360, 1, "Spread", "°", "360: in all directions", _attack_form)
			_number(now, "shot_speed", 20, 2000, 1, "Speed", "px/s", "", _attack_form)
			_number(now, "shot_size", 2, 60, 1, "Half width", "px", "", _attack_form)
			_number(now, "reach", 10, 4000, 1, "Flies", "px", "", _attack_form)
		_:
			_number(now, "reach", 10, 2000, 1, "Reaches", "px", "", _attack_form)
			if now.kind == EnemyAttack.Kind.SWING:
				_number(now, "angle", 5, 360, 1, "Width", "°", "", _attack_form)
	label(_attack_form, "Pictures", "title")
	var pictures := HFlowContainer.new()
	_attack_form.add_child(pictures)
	_picture(pictures, now, "ready_picture", "Gets ready")
	_picture(pictures, now, "hit_picture", "Hits")
	if now.kind == EnemyAttack.Kind.SHOT:
		_picture(pictures, now, "shot_picture", "The shot")
	if Engine.is_editor_hint():
		label(_attack_form, "Sound", "title")
		var sound := EditorResourcePicker.new()
		sound.base_type = "AudioStream"
		sound.edited_resource = now.sound
		sound.resource_changed.connect(func(to: Resource) -> void:
			remember()
			now.sound = to
			changed())
		_attack_form.add_child(sound)
	button(_attack_form, "Remove this attack", func() -> void:
		remember()
		def.attacks.erase(now)
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## Like picture_slot, for something other than the enemy itself.
func _picture(parent: Control, target: Resource, key: String, title: String) -> void:
	var column := VBoxContainer.new()
	parent.add_child(column)
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(56, 56) * unit
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.icon = target.get(key)
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.text = "" if slot.icon else "+"
	slot.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove.\nEmpty: the usual picture."
	_plain_icon(slot)
	var put := func(picture: Texture2D) -> void:
		remember()
		target.set(key, picture)
		changed(true)
	slot.pressed.connect(func() -> void:
		var stand_in := IconTarget.new()
		stand_in.name = "%s %s" % [def.name, title]
		stand_in.icon = target.get(key)
		make_picture_for(stand_in, func() -> void: put.call(stand_in.icon)))
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			put.call(null))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: put.call(dropped_picture(data)))
	column.add_child(slot)
	column.add_child(caption(title))


# --- Trying it ----------------------------------------------------------------


func _build_trial() -> void:
	var page := VBoxContainer.new()
	page.name = "Try it"
	_tabs.add_child(page)
	var row := HFlowContainer.new()
	page.add_child(row)
	row.add_child(caption("Player:"))
	_skill = options(Trial.SKILL_NAMES, 0, func(_at: int) -> void: restart())
	row.add_child(_skill)
	row.add_child(caption("  Enemies:"))
	_how_many = number_box(1, 1, 8, 1, func(_to: float) -> void: _forget_trial())
	_how_many.allow_greater = false
	row.add_child(_how_many)
	button(row, "Again", restart)
	var slow := CheckBox.new()
	slow.text = "Slow"
	slow.tooltip_text = "Four times slower"
	slow.toggled.connect(func(on: bool) -> void: _arena.speed = 0.25 if on else 1.0)
	row.add_child(slow)
	button(row, "▶ In the game", try_in_game, "Starts the game in a room with this enemy")
	_arena = Arena.new()
	_arena.unit = unit
	_arena.custom_minimum_size = Vector2(280, 180) * unit
	_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena.ended.connect(func(text: String) -> void: _last.text = text)
	page.add_child(_arena)
	_last = label(page, "")
	_results = VBoxContainer.new()
	_results.add_theme_constant_override("separation", 0)
	page.add_child(_results)
	_show_results()


## The player of the trial has the numbers of game/values.gd, as changed in game/values.tscn.
func _read_numbers() -> void:
	_numbers.clear()
	for value: Dictionary in Store.list():
		_numbers[value["name"]] = value["value"]


## One wave with as many of them as wanted.
func _foes() -> Array[Array]:
	var wave := []
	wave.resize(int(_how_many.value))
	wave.fill(def)
	return [wave]


func restart() -> void:
	_last.text = ""
	if def:
		_read_numbers()
		_arena.start(_foes(), _skill.selected, _numbers)


## Lets every kind of player fight it many times; a few fights per frame, so that the editor does not stop.
func fight_many() -> void:
	_score.clear()
	_read_numbers()
	for skill: int in SKILLS:
		_score[skill] = {"fights": 0, "won": 0, "lost": 0.0, "time": 0.0, "damage_by": {}}
	_is_scoring = def != null
	_show_results()


func _score_some() -> void:
	var until := Time.get_ticks_msec() + 12
	for skill: int in SKILLS:
		var sum: Dictionary = _score[skill]
		while sum["fights"] < FIGHTS:
			var one := Trial.fight(_foes(), skill, _numbers)
			sum["fights"] += 1
			sum["won"] += int(one["won"])
			sum["lost"] += one["lost"]
			sum["time"] += one["time"]
			for what: String in one["damage_by"]:
				sum["damage_by"][what] = sum["damage_by"].get(what, 0) + one["damage_by"][what]
			if Time.get_ticks_msec() > until:
				_show_results()
				return
	_is_scoring = false
	_show_results()


func _show_results() -> void:
	clear(_results)
	if _score.is_empty():
		button(_results, "Fight %d times" % FIGHTS, fight_many, "Three kinds of players fight it on their own, each %d times" % FIGHTS).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	var health := float(Store.start_value("health", 1))
	var all := {}
	for skill: int in SKILLS:
		var sum: Dictionary = _score[skill]
		if sum["fights"] == 0:
			continue
		label(_results, "%s: wins %d of %d, loses %.1f of %d health, %.0f s." % [Trial.SKILL_NAMES[skill], sum["won"], sum["fights"], sum["lost"] / sum["fights"], roundi(health), sum["time"] / sum["fights"]])
		for what: String in sum["damage_by"]:
			all[what] = all.get(what, 0) + sum["damage_by"][what]
	if all:
		var whole := 0.0
		for what: String in all:
			whole += all[what]
		var parts := PackedStringArray()
		var names := all.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return all[a] > all[b])
		for what: String in names:
			parts.append("%s %d%%" % [what, roundi(all[what] / whole * 100.0)])
		label(_results, "Damage came from: %s." % ", ".join(parts), "dim")


func try_in_game() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene == "":
		OS.alert("The project has no main scene yet. Choose one in Project Settings > Application > Run.")
	elif def:
		play_with("TRY_ENEMY", def.id(), scene)
