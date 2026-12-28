class_name Dungeon
extends Node2D
## A dungeon in the game: builds the rooms, shows a room when the player comes in, shuts and opens doors,
## and knows where walls are. Put it in a scene together with a player (in the group "player").

signal room_entered(number: int)
signal message(text: String)
## The player went down the last stairs.
signal finished

const CELL := DungeonRoom.CELL
const EnemyScene := preload("res://mechanics/enemies/enemy.tscn")
const Door := preload("door.gd")
const RoomView := preload("room_view.gd")
const Prop := preload("prop.gd")
const Switch := preload("switch.gd")
const Gate := preload("gate.gd")
const ArrowTrap := preload("arrow_trap.gd")
const LooseCell := preload("loose_cell.gd")
const FightView := preload("res://mechanics/battle/fight_view.gd")
## Set by the "In the game" buttons of the editor.
const TRY := "TRY_DUNGEON"
const TRY_ROOM := "TRY_ROOM"
const TRY_NUMBER := "TRY_NUMBER"
const TRY_ENEMY := "TRY_ENEMY"
const TRY_PLACE := "TRY_PLACE"
## Layers of the bodies: walls stop everybody, pits only those who walk, holes only enemies who walk.
const WALLS := 1
const PITS := 2
const HOLES := 4
const WAYS := {"up": Vector2.UP, "right": Vector2.RIGHT, "down": Vector2.DOWN, "left": Vector2.LEFT}

## The dungeon it begins with: a file of res://dungeons/ without ".tres".
@export var first := ""
## For random dungeons: the same number makes the same dungeon. 0: a new one every time.
@export var number := 0

var def: DungeonDef
var plan: DungeonPlan
## The room the player is in.
var here := -1
## Keys the player has, from DungeonLists.LOCKS. The same one can be there more than once if it is used up.
var keys: Array[String] = []

var _views: Array[RoomView] = []
var _doors: Array[Door] = []
## Cells that are shut right now.
var _shut: Dictionary[Vector2i, bool] = {}
## Doors that lead somewhere, in cells of the dungeon.
var _open: Dictionary[Vector2i, bool] = {}
var _walk := AStarGrid2D.new()
var _fly := AStarGrid2D.new()
var _leaving := false
## Everything between the player and the enemies happens here.
var fight := Fight.new()
## Pictures that nobody holds are gone right after they were drawn.
var _held := []
## Cells that have turned into something else.
var _changed: Dictionary[Vector2i, String] = {}
## Who was hurt by the floor -> seconds until it can happen again.
var _burnt := {}
## The last place where the player stood on firm ground.
var _firm := Vector2.ZERO
var _music := AudioStreamPlayer.new()


func _ready() -> void:
	y_sort_enabled = true
	fight.is_blocked = is_blocked
	fight.summoned.connect(_on_summoned)
	fight.told.connect(message.emit)
	fight.plays.connect(play_at)
	fight.changes.connect(change_value)
	fight.blasted.connect(_on_blasted)
	fight.heard.connect(func(sound: String) -> void: Sounds.play(sound))
	fight.foe_hurt.connect(func(foe: EnemyBrain, _damage: int) -> void:
		if foe.def.sound_hurt == null:
			Sounds.play("enemy_hurt"))
	Gear.powers_used.connect(_on_powers_used)
	_held = [EffectDef.all(), EnemyDef.all()]
	if OS.has_environment(TRY_NUMBER):
		number = int(OS.get_environment(TRY_NUMBER))
	if OS.has_environment(TRY_ENEMY):
		_build_arena(OS.get_environment(TRY_ENEMY))
	elif OS.has_environment(TRY_ROOM):
		_build_one(OS.get_environment(TRY_ROOM))
	else:
		go_to(OS.get_environment(TRY) if OS.has_environment(TRY) else first)
		if OS.has_environment(TRY_PLACE):
			_begin_at(int(OS.get_environment(TRY_PLACE)))


## Something from DungeonLists.MOMENTS: its sound, and its words. with: a name or a number for them.
func happens(moment: String, with: Variant = null) -> void:
	Sounds.play(MadeLists.value(DungeonLists.MOMENTS, moment, "sound"))
	var text: String = MadeLists.value(DungeonLists.MOMENTS, moment, "text")
	if text:
		message.emit(text % with if with != null and (text.contains("%s") or text.contains("%d")) else text)


## How a room looks.
func look_of(room: int) -> DungeonLook:
	return DungeonLook.of(def, plan.rooms[room] if room >= 0 and room < plan.rooms.size() else null)


## A sound that belongs to a place.
func play_at(sound: AudioStream, at: Vector2) -> void:
	var voice := AudioStreamPlayer2D.new()
	voice.stream = sound
	voice.position = at
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.play()


## Changes a value of the game or what is in the bag.
func change_value(change: ValueChange) -> void:
	if change.value.begins_with(ValueList.ITEM):
		var item := change.value.trim_prefix(ValueList.ITEM)
		Gear.give(item, int(change.applied(Gear.count(item), Gear.read)) - Gear.count(item))
	elif change.value in Game:
		Game.set(change.value, change.applied(Game.get(change.value), Gear.read))


## Is this enemy there at all, as the game is now?
func is_wanted(enemy_def: EnemyDef) -> bool:
	return ValueCheck.all_hold(enemy_def.checks, func(key: String) -> Variant:
		return Gear.count(key.trim_prefix(ValueList.ITEM)) if key.begins_with(ValueList.ITEM) else Gear.read(key) if key.contains(":") else Game.get(key))


func player() -> Node2D:
	return get_tree().get_first_node_in_group("player")


# --- Building -----------------------------------------------------------------


func go_to(key: String) -> void:
	var next := DungeonDef.read(key)
	if next == null:
		message.emit("The dungeon \"%s\" does not exist." % key)
		return
	build(next, next.make(number if number else randi_range(1, 999999)))


## Begins in the middle of the dungeon, with the keys the player would have by then.
func _begin_at(place: int) -> void:
	if plan == null or place < 0 or place >= plan.places.size() or plan.rooms[place] == null:
		return
	for before in plan.route():
		if before == place:
			break
		if plan.places[before].key:
			keys.append(plan.places[before].key)
	var doors := plan.open_doors(place)
	var at := plan.rooms[place].start_cell() if doors.is_empty() or plan.start == place else plan.rooms[place].behind(doors[0])
	var hero := player()
	if hero:
		hero.global_position = to_global(middle(plan.places[place].at + at))
		if hero.has_method("arrived"):
			hero.arrived()


## Only this room, to try it.
func _build_one(key: String) -> void:
	var place := DungeonPlace.new()
	place.room = key
	build(DungeonDef.new(), [place] as Array[DungeonPlace])


## An empty room with this enemy in it.
func _build_arena(key: String) -> void:
	var room := DungeonRoom.new()
	room.rows = PackedStringArray(["#".repeat(15)])
	for i in 9:
		room.rows.append("#" + ".".repeat(13) + "#")
	room.rows.append("#".repeat(15))
	for put: Array in [["start", Vector2i(7, 8)], ["enemy", Vector2i(7, 3)], ["torch", Vector2i(1, 1)], ["torch", Vector2i(13, 1)], ["torch", Vector2i(1, 9)], ["torch", Vector2i(13, 9)]]:
		var thing := DungeonThing.new()
		thing.kind = put[0]
		thing.at = put[1]
		thing.enemy = key
		room.things.append(thing)
	var place := DungeonPlace.new()
	place.room = "arena"
	var shelf := RoomShelf.new()
	shelf.put("arena", room)
	build(DungeonDef.new(), [place] as Array[DungeonPlace], shelf)


func build(new_def: DungeonDef, places: Array[DungeonPlace], shelf: RoomShelf = null) -> void:
	for child in get_children():
		if child != _music:
			remove_child(child)
			child.queue_free()
	_views.clear()
	_doors.clear()
	_shut.clear()
	_open.clear()
	_changed.clear()
	_burnt.clear()
	keys.clear()
	fight.clear()
	for on_floor: bool in [true, false]:
		add_child(FightView.new(fight, on_floor))
	here = -1
	_leaving = false
	def = new_def
	plan = DungeonPlan.new(places, shelf)
	if plan.start < 0:
		message.emit("\"%s\" has no rooms that fit together. Look at it in the Dungeon screen." % def.name)
		return
	for i in places.size():
		for door in plan.open_doors(i):
			_open[places[i].at + door] = true
	_build_walls()
	for i in places.size():
		if plan.rooms[i]:
			_build_room(i)
	for joint in plan.joints:
		var closes: bool = plan.rooms[joint["a"]].closes or plan.rooms[joint["b"]].closes
		if joint["lock"] or closes:
			var door := Door.new()
			door.set_up(self, joint)
			add_child(door)
			_doors.append(door)
	var hero := player()
	if hero:
		hero.global_position = to_global(middle(places[plan.start].at + plan.rooms[plan.start].start_cell()))
		if hero.has_method("arrived"):
			hero.arrived()
		hero.fight = fight
		hero.dungeon = self
		_firm = hero.global_position
		fight.set_hero(hero.brain)
	if def.resource_path:
		happens("enters", def.says if def.says else def.name)
	_play_music()


## One body for all walls and one for all pits; neighboring cells become one long shape.
func _build_walls() -> void:
	var area := Rect2i()
	for cell in plan.owner:
		area = Rect2i(cell, Vector2i.ONE) if area.size == Vector2i.ZERO else area.merge(Rect2i(cell, Vector2i.ONE))
	area = area.grow(1)
	for grid: AStarGrid2D in [_walk, _fly]:
		grid.region = area
		grid.cell_size = Vector2(CELL, CELL)
		grid.offset = Vector2(CELL, CELL) / 2.0
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
	var bodies := {}
	for each: int in [WALLS, PITS, HOLES]:
		bodies[each] = StaticBody2D.new()
		bodies[each].collision_layer = each
		add_child(bodies[each])
	for y in range(area.position.y, area.end.y):
		var from := area.position.x
		var before := 0
		for x in range(area.position.x, area.end.x + 1):
			var layer := 0
			if x < area.end.x:
				var kind := kind_at(Vector2i(x, y))
				var rules := DungeonLists.cell(kind) if kind else {}
				# Cells that can change have a body of their own.
				layer = WALLS if rules.is_empty() else layer_of(rules)
				_grid_cell(Vector2i(x, y), rules)
				if rules.is_empty() or rules["loose"]:
					layer = 0
			if layer != before:
				if before:
					_add_shape(bodies[before], Rect2i(from, y, x - from, 1))
				from = x
				before = layer


## What a kind of cell stops: WALLS, PITS, HOLES or nothing (0).
static func layer_of(rules: Dictionary) -> int:
	return WALLS if rules["blocks"] == "all" else PITS if rules["blocks"] == "walkers" else HOLES if rules["back"] else 0


## For looking for a way.
func _grid_cell(cell: Vector2i, rules: Dictionary) -> void:
	var solid: bool = rules.is_empty() or rules["blocks"] == "all"
	_fly.set_point_solid(cell, solid)
	_walk.set_point_solid(cell, solid or not rules["walkable"])
	_walk.set_point_weight_scale(cell, 1.0 if rules.is_empty() else rules["avoid"])


func _add_shape(body: StaticBody2D, cells: Rect2i) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(cells.size * CELL)
	shape.shape = box
	shape.position = Vector2(cells.position * CELL) + box.size / 2.0
	body.add_child(shape)


func _build_room(i: int) -> void:
	var place := plan.places[i]
	var room := plan.rooms[i]
	var view := RoomView.new()
	view.set_up(self, room, plan.open_doors(i))
	view.position = Vector2(place.at * CELL)
	add_child(view)
	_views.append(view)
	view.number = i
	for cell in room.cells():
		if DungeonLists.cell(room.cell(cell))["loose"]:
			var loose := LooseCell.new()
			loose.set_up(self, view, cell, place.at + cell, room.cell(cell))
			add_child(loose)
	for thing: DungeonThing in room.things:
		if thing == null or randf() > thing.chance:
			continue
		var does := thing.does()
		if does == "enemy":
			var enemy_def := EnemyDef.read(thing.enemy)
			if enemy_def and not is_wanted(enemy_def):
				continue
			if enemy_def and thing.wave <= 1:
				add_enemy(enemy_def, middle(place.at + thing.at), i)
			elif enemy_def:
				view.waiting.append(thing)
		elif does in ["switch", "gate", "shoots"]:
			var made: Node2D = Switch.new() if does == "switch" else Gate.new() if does == "gate" else ArrowTrap.new()
			made.set_up(self, thing, i)
			made.position = middle(place.at + thing.at)
			add_child(made)
			made.visible = false
			view.things.append(made)
			if does == "switch":
				view.switches.append(made)
		elif does != "start":
			var prop := Prop.new()
			prop.set_up(self, thing, i, room.cell(thing.at) == DungeonRoom.WALL)
			prop.position = middle(place.at + thing.at)
			prop.visible = false
			add_child(prop)
			if does == "chest" and place.key and thing.at == room.key_cell():
				prop.key = place.key
			elif does == "carry":
				view.portals.append(prop)
			view.things.append(prop)
	if place.key and room.thing_at(room.key_cell()) == null and not room.closes:
		add_child(_key(i))


func add_enemy(enemy_def: EnemyDef, at: Vector2, room: int) -> void:
	var enemy := EnemyScene.instantiate()
	enemy.set_up(self, enemy_def, room)
	enemy.position = at
	add_child(enemy)
	_views[room].enemies.append(enemy)
	enemy.died.connect(_on_enemy_died.bind(enemy, room))


## Called by another enemy, or what is left of one.
func _on_summoned(enemy_def: EnemyDef, at: Vector2) -> void:
	if here < 0:
		return
	add_enemy(enemy_def, at, here)
	var made: Node = _views[here].enemies.back()
	made.brain.is_called = true
	made.wake()
	made.brain.notice()


func _on_powers_used(powers: Array) -> void:
	if fight.hero:
		fight.run(powers, FightPower.When.USED, fight.hero, fight.hero.at, fight._nearest(fight.hero.at))


## The next enemies of a room, once those before them are dead.
func _next_wave(room: int) -> void:
	var view := _views[room]
	if not view.enemies.is_empty() or view.waiting.is_empty():
		return
	var now: int = view.waiting.map(func(thing: DungeonThing) -> int: return thing.wave).min()
	if view.seen and view.has_meta("fought"):
		happens("wave")
	view.set_meta("fought", true)
	for thing in view.waiting.duplicate():
		if thing.wave == now:
			view.waiting.erase(thing)
			add_enemy(EnemyDef.read(thing.enemy), middle(plan.places[room].at + thing.at), room)
	for enemy in view.enemies:
		enemy.wake()


## Is a gate of this color open in this room?
func is_gate_open(room: int, circuit: String) -> bool:
	var when: String = DungeonLists.whole(DungeonLists.CIRCUITS, circuit)["when"]
	if when == "dead":
		return _views[room].seen and not is_fight(room)
	var mine := _views[room].switches.filter(func(one: Node) -> bool: return one.thing.circuit == circuit)
	var down := func(one: Node) -> bool: return one.is_down
	return mine.any(down) if when == "one" else not mine.is_empty() and mine.all(down)


func _key(room: int) -> Node2D:
	var key := preload("pickup.gd").new()
	key.set_up(self, "key", plan.places[room].key)
	key.position = middle(plan.places[room].at + plan.rooms[room].key_cell())
	_views[room].things.append(key)
	key.visible = _views[room].seen
	return key


# --- Cells --------------------------------------------------------------------


static func cell_of(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())


static func middle(cell: Vector2i) -> Vector2:
	return Vector2(cell * CELL) + Vector2(CELL, CELL) / 2.0


## What is in this cell of the dungeon? Doors that lead nowhere are wall.
func kind_at(cell: Vector2i) -> String:
	var owner_number: int = plan.owner.get(cell, -1)
	if owner_number < 0:
		return DungeonRoom.NOTHING
	if _open.has(cell):
		return DungeonRoom.FLOOR
	return _changed.get(cell, plan.rooms[owner_number].cell(cell - plan.places[owner_number].at))


## Nothing can be seen or shot through walls and shut doors.
func is_blocked(at: Vector2) -> bool:
	var cell := cell_of(at)
	var kind := kind_at(cell)
	return kind == DungeonRoom.NOTHING or _shut.has(cell) or DungeonLists.cell(kind)["sight"]


func sees(from: Vector2, to: Vector2) -> bool:
	var parts := ceili(from.distance_to(to) / 14.0)
	for i in parts:
		if is_blocked(from.lerp(to, (i + 1.0) / parts)):
			return false
	return true


## Is there room to walk there in a straight line?
func is_free_way(from: Vector2, to: Vector2, flies: bool) -> bool:
	var side := from.direction_to(to).orthogonal() * 15.0
	var parts := ceili(from.distance_to(to) / 14.0)
	for i in parts:
		var at := from.lerp(to, (i + 1.0) / parts)
		for edge: Vector2 in [at + side, at - side]:
			if is_blocked(edge):
				return false
			var rules := DungeonLists.cell(kind_at(cell_of(edge)))
			if rules["blocks"] == "all" or not flies and (not rules["walkable"] or rules["avoid"] > 1.0):
				return false
	return true


## The next point on the way there.
func way_to(from: Vector2, to: Vector2, flies: bool) -> Vector2:
	if is_free_way(from, to, flies):
		return to
	var grid := _fly if flies else _walk
	var a := cell_of(from)
	var b := cell_of(to)
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return to
	var path := grid.get_point_path(a, b, true)
	# The first point is the cell it is in.
	for i in range(path.size() - 1, 0, -1):
		if i <= 6 and is_free_way(from, path[i], flies):
			return path[i]
	return path[1] if path.size() > 1 else to


func set_shut(cells: Array[Vector2i], shut: bool) -> void:
	for cell in cells:
		if shut:
			_shut[cell] = true
		else:
			_shut.erase(cell)
		_walk.set_point_solid(cell, shut)
		_fly.set_point_solid(cell, shut)


## A cell has turned into something else (or is asked for the first time).
func cell_changed(cell: Vector2i, key: String) -> void:
	_changed[cell] = key
	_grid_cell(cell, DungeonLists.cell(key))


## Somebody who can break the floor is standing there.
func is_somebody_at(cell: Vector2i) -> bool:
	var hero := player()
	if hero and cell_of(to_local(hero.global_position)) == cell and hero.brain.state != HeroBrain.State.DODGE:
		return true
	return get_tree().get_nodes_in_group("enemies").any(func(enemy: Node2D) -> bool: return enemy.visible and not enemy.brain.def.flies and cell_of(enemy.position) == cell)


# --- What the floor does ------------------------------------------------------


## Does a trap that rests in between work right now?
func is_working(rules: Dictionary) -> bool:
	var rests := DungeonLists.number(rules, "rests", Gear.value)
	if rests <= 0.0:
		return true
	var works := DungeonLists.number(rules, "works", Gear.value)
	return fmod(Time.get_ticks_msec() / 1000.0, maxf(rests + works, 0.1)) > rests


## The record of what somebody is standing on; empty in the dark.
func ground_at(at: Vector2) -> Dictionary:
	var kind := kind_at(cell_of(at))
	return DungeonLists.cell(kind) if kind else {}


## How somebody who wants to walk like this really moves here. before: how they moved a moment ago.
func walk_on(wish: Vector2, before: Vector2, at: Vector2, delta: float) -> Vector2:
	var ground := ground_at(at)
	if ground.is_empty():
		return wish
	var result: Vector2 = wish * ground["speed"]
	if ground["slides"] > 0.0:
		result = before.lerp(result, clampf(delta * lerpf(14.0, 1.2, ground["slides"]), 0.0, 1.0))
	if ground["moves"]:
		result += WAYS[ground["way"]] * ground["moves"]
	return result


## Lava, spikes, poison, holes.
func _step_ground(delta: float) -> void:
	for who: Object in _burnt.keys():
		_burnt[who] -= delta
		if _burnt[who] <= 0.0:
			_burnt.erase(who)
	var hero := player()
	if hero and hero.brain.health > 0:
		var at := to_local(hero.global_position)
		var ground := ground_at(at)
		if ground.is_empty():
			return
		if ground["safe"] and not _shut.has(cell_of(at)):
			_firm = hero.global_position
		if ground["back"]:
			if hero.brain.state != HeroBrain.State.DODGE:
				_fall(hero, ground)
		elif ground["who"] != "enemies":
			_hurt_by_ground(hero.brain, ground)
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if enemy.visible and not enemy.brain.def.flies and not enemy.is_dead():
			var ground := ground_at(enemy.position)
			if ground and ground["who"] != "player":
				_hurt_by_ground(enemy.brain, ground)


func _hurt_by_ground(who: RefCounted, ground: Dictionary) -> void:
	var damage := DungeonLists.number(ground, "hurts", Gear.value)
	if damage <= 0.0 and ground["effect"] == "" or not is_working(ground):
		return
	var is_hero := who is HeroBrain
	if damage > 0.0:
		if not is_hero and _burnt.has(who):
			return
		if is_hero and not fight.hurt_hero(damage, ground["kind"], Vector2.ZERO, "Traps"):
			return
		if not is_hero:
			fight.hurt_foe(who, damage, ground["kind"], Vector2.ZERO, ground["name"], false, false)
	elif _burnt.has(who) or is_hero and who.state == HeroBrain.State.DODGE:
		return
	_burnt[who] = ground["every"]
	Sounds.play(ground["sound"])
	if ground["effect"]:
		fight.give(who, ground["effect"])


## Into a hole, and back where the ground was firm.
func _fall(hero: Node2D, ground: Dictionary) -> void:
	var damage := DungeonLists.number(ground, "hurts", Gear.value)
	happens("falls")
	hero.global_position = _firm
	if hero.has_method("arrived"):
		hero.arrived(false)
	if damage > 0.0:
		fight.hurt_hero(damage, ground["kind"], Vector2.ZERO, ground["name"])


## Explosions break walls, pots and other barrels.
func _on_blasted(at: Vector2, radius: float) -> void:
	for each: Node2D in get_tree().get_nodes_in_group("breakable"):
		if each.visible and each.position.distance_to(at) < radius + CELL * 0.45:
			# One after the other, so that a row of barrels does not go off at once.
			_break_later(each, at.distance_to(each.position) / 900.0)


func _break_later(what: Node2D, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	if is_instance_valid(what) and not what.is_queued_for_deletion():
		what.break_it("blast")


## A barrel goes off. It does not care who is standing there.
func explode(at: Vector2, rules: Dictionary) -> void:
	for by_hero: bool in [true, false]:
		fight.blast(at, rules["blast"], rules["damage"], rules["kind"], 60.0, rules["effect"], rules["name"], by_hero)


## Another portal of the same color in this room.
func carry(from: Node2D, room: int) -> void:
	var same := _views[room].portals.filter(func(one: Node2D) -> bool: return is_instance_valid(one) and one.thing.circuit == from.thing.circuit)
	if same.size() < 2:
		return
	var to: Node2D = same[(same.find(from) + 1) % same.size()]
	var hero := player()
	happens("carried")
	from.arrive()
	to.arrive()
	hero.global_position = to_global(to.position)
	if hero.has_method("arrived"):
		hero.arrived(false)


# --- Playing ------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	var hero := player()
	# They may be changed while the game runs.
	for key: String in Fight.RULES:
		if key in Game:
			fight.numbers[key] = Gear.value(key)
	fight.step(delta)
	if plan and not _leaving:
		_step_ground(delta)
	if hero == null or plan == null or _leaving:
		return
	var at := to_local(hero.global_position)
	var room: int = plan.owner.get(cell_of(at), -1)
	if room < 0:
		return
	if room != here:
		here = room
		var is_new := not _views[room].seen
		_views[room].show_room()
		_next_wave(room)
		for enemy in _views[room].enemies:
			enemy.wake()
		room_entered.emit(room)
		if is_new:
			if plan.rooms[room].says:
				message.emit(plan.rooms[room].says)
			if not is_fight(room):
				_clear(room)
	if plan.rooms[here].closes and is_fight(here):
		# Not while the player is still standing in the doorway.
		for joint in plan.joints_of(here):
			var door: Vector2i = plan.places[here].at + (joint["door_a"] if joint["a"] == here else joint["door_b"])
			if middle(door).distance_to(at) < CELL * 0.95:
				return
		for door in _doors:
			if door.belongs_to(here):
				door.shut()


## Nobody walks through this cell, but one can see past it.
func set_solid(cell: Vector2i, solid := true) -> void:
	_walk.set_point_solid(cell, solid)
	_fly.set_point_solid(cell, solid)


## A table, a crate: gives this node a body.
func put_in_the_way(what: Node2D, cell: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = WALLS
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(CELL, CELL) * 0.84
	shape.shape = box
	body.add_child(shape)
	what.add_child(body)
	set_solid(cell)


## The reward of a room, once.
func _clear(room: int) -> void:
	if _views[room].is_cleared:
		return
	_views[room].is_cleared = true
	var texts := PackedStringArray()
	for change in plan.rooms[room].gives:
		if change:
			change_value(change)
			texts.append(ValueList.change_text(change, ValueList.list()))
	Game.health = mini(Game.health, int(Gear.value("max_health")))
	if texts:
		message.emit("   ".join(texts))


func _play_music() -> void:
	if _music.get_parent() == null:
		add_child(_music)
		_music.finished.connect(_music.play)
		if AudioServer.get_bus_index("Music") >= 0:
			_music.bus = "Music"
	var wanted := look_of(-1).music
	if _music.stream != wanted:
		_music.stream = wanted
		if wanted:
			_music.play()


## Has the player been in this room?
func is_known(room: int) -> bool:
	return _views[room].seen


## Are there enemies left in this room?
func is_fight(room: int) -> bool:
	return not _views[room].enemies.is_empty() or not _views[room].waiting.is_empty()


func _on_enemy_died(enemy: Node, room: int) -> void:
	_views[room].enemies.erase(enemy)
	if _views[room].enemies.is_empty() and not _views[room].waiting.is_empty():
		_next_wave.call_deferred(room)
	if is_fight(room):
		return
	for door in _doors:
		if door.belongs_to(room):
			door.open_after_fight()
	happens("cleared")
	_clear(room)
	if plan.rooms[room].closes:
		happens("doors_open")
		if plan.places[room].key and plan.rooms[room].thing_at(plan.rooms[room].key_cell()) == null:
			add_child.call_deferred(_key(room))


func take_key(key: String) -> void:
	if not keys.has(key) or DungeonLists.lock(key)["used_up"]:
		keys.append(key)
	happens("key", MadeLists.title(DungeonLists.LOCKS, key))


## It opened something. Most keys are kept.
func use_key(key: String) -> void:
	if DungeonLists.lock(key)["used_up"]:
		keys.erase(key)


## Called by the stairs.
func leave() -> void:
	if _leaving or is_fight(here):
		return
	_leaving = true
	happens("stairs")
	for change in def.gives:
		if change:
			change_value(change)
	if def.next == "" or DungeonDef.read(def.next) == null:
		finished.emit()
	else:
		number = 0
		go_to.call_deferred(def.next)
