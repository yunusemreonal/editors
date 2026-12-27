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
const Spikes := preload("spikes.gd")
const Switch := preload("switch.gd")
const Gate := preload("gate.gd")
const ArrowTrap := preload("arrow_trap.gd")
const CrackedWall := preload("cracked_wall.gd")
const FightView := preload("res://mechanics/battle/fight_view.gd")
## Set by the "In the game" buttons of the editor.
const TRY := "TRY_DUNGEON"
const TRY_ROOM := "TRY_ROOM"
const TRY_NUMBER := "TRY_NUMBER"
const TRY_ENEMY := "TRY_ENEMY"
const TRY_PLACE := "TRY_PLACE"
## Layers of the bodies: walls stop everybody, pits only those who walk.
const WALLS := 1
const PITS := 2

## The dungeon it begins with: a file of res://dungeons/ without ".tres".
@export var first := ""
## For random dungeons: the same number makes the same dungeon. 0: a new one every time.
@export var number := 0

var def: DungeonDef
var plan: DungeonPlan
## The room the player is in.
var here := -1
## Colors of the keys the player has.
var keys: Array[int] = []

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


func _ready() -> void:
	y_sort_enabled = true
	fight.is_blocked = is_blocked
	fight.colors = Game.damage_kinds
	fight.summoned.connect(_on_summoned)
	fight.told.connect(message.emit)
	fight.heard.connect(func(sound: String) -> void: Sounds.play(sound))
	fight.foe_hurt.connect(func(_foe: EnemyBrain, _damage: int) -> void: Sounds.play("enemy_hurt"))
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
	for put: Array in [[DungeonThing.Kind.START, Vector2i(7, 8)], [DungeonThing.Kind.ENEMY, Vector2i(7, 3)], [DungeonThing.Kind.TORCH, Vector2i(1, 1)], [DungeonThing.Kind.TORCH, Vector2i(13, 1)], [DungeonThing.Kind.TORCH, Vector2i(1, 9)], [DungeonThing.Kind.TORCH, Vector2i(13, 9)]]:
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
		remove_child(child)
		child.queue_free()
	_views.clear()
	_doors.clear()
	_shut.clear()
	_open.clear()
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
		fight.set_hero(hero.brain)
	message.emit(def.name if def.resource_path else "")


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
	var walls := StaticBody2D.new()
	walls.collision_layer = WALLS
	add_child(walls)
	var pits := StaticBody2D.new()
	pits.collision_layer = PITS
	add_child(pits)
	for y in range(area.position.y, area.end.y):
		var from := area.position.x
		var before := ""
		for x in range(area.position.x, area.end.x + 1):
			var kind := kind_at(Vector2i(x, y)) if x < area.end.x else ""
			if x < area.end.x:
				var solid := kind == DungeonRoom.WALL or kind == DungeonRoom.NOTHING
				_walk.set_point_solid(Vector2i(x, y), solid or kind == DungeonRoom.PIT)
				_fly.set_point_solid(Vector2i(x, y), solid)
				if kind == DungeonRoom.SPIKES:
					_walk.set_point_weight_scale(Vector2i(x, y), 5.0)
			if kind != before:
				if before == DungeonRoom.WALL:
					_add_shape(walls, Rect2i(from, y, x - from, 1))
				elif before == DungeonRoom.PIT:
					_add_shape(pits, Rect2i(from, y, x - from, 1))
				from = x
				before = kind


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
	view.set_up(room, plan.open_doors(i), def)
	view.position = Vector2(place.at * CELL)
	add_child(view)
	_views.append(view)
	view.number = i
	for cell in room.cells():
		if room.cell(cell) == DungeonRoom.SPIKES:
			var spikes := Spikes.new()
			spikes.position = middle(cell)
			view.add_child(spikes)
		elif room.cell(cell) == DungeonRoom.CRACKED:
			var wall := CrackedWall.new()
			wall.set_up(self, view, cell, place.at + cell)
			add_child(wall)
	for thing: DungeonThing in room.things:
		if thing == null or randf() > thing.chance:
			continue
		if thing.kind == DungeonThing.Kind.ENEMY:
			var enemy_def := EnemyDef.read(thing.enemy)
			if enemy_def and thing.wave <= 1:
				add_enemy(enemy_def, middle(place.at + thing.at), i)
			elif enemy_def:
				view.waiting.append(thing)
		elif thing.kind in [DungeonThing.Kind.SWITCH, DungeonThing.Kind.GATE, DungeonThing.Kind.ARROWS]:
			var made: Node2D = Switch.new() if thing.kind == DungeonThing.Kind.SWITCH else Gate.new() if thing.kind == DungeonThing.Kind.GATE else ArrowTrap.new()
			made.set_up(self, thing, i)
			made.position = middle(place.at + thing.at)
			add_child(made)
			made.visible = false
			view.things.append(made)
			if thing.kind == DungeonThing.Kind.SWITCH:
				view.switches.append(made)
		elif thing.kind != DungeonThing.Kind.START:
			var prop := Prop.new()
			prop.set_up(self, thing, i, room.cell(thing.at) == DungeonRoom.WALL)
			prop.position = middle(place.at + thing.at)
			prop.visible = false
			add_child(prop)
			if thing.kind == DungeonThing.Kind.CHEST and place.key and thing.at == room.key_cell():
				prop.key = place.key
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
	for thing in view.waiting.duplicate():
		if thing.wave == now:
			view.waiting.erase(thing)
			add_enemy(EnemyDef.read(thing.enemy), middle(plan.places[room].at + thing.at), room)
	for enemy in view.enemies:
		enemy.wake()


## Is a gate of this color open in this room? 0: when all enemies are dead.
func is_gate_open(room: int, circuit: int) -> bool:
	if circuit == 0:
		return _views[room].seen and not is_fight(room)
	var mine := _views[room].switches.filter(func(one: Node) -> bool: return one.thing.circuit == circuit)
	return not mine.is_empty() and mine.all(func(one: Node) -> bool: return one.is_down)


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
	var kind := plan.rooms[owner_number].cell(cell - plan.places[owner_number].at)
	# As long as a cracked wall stands, its cell is shut.
	return DungeonRoom.FLOOR if kind == DungeonRoom.CRACKED else kind


## Nothing can be seen or shot through walls and shut doors.
func is_blocked(at: Vector2) -> bool:
	var cell := cell_of(at)
	var kind := kind_at(cell)
	return kind == DungeonRoom.WALL or kind == DungeonRoom.NOTHING or _shut.has(cell)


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
			if is_blocked(edge) or (not flies and kind_at(cell_of(edge)) in [DungeonRoom.PIT, DungeonRoom.SPIKES]):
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


# --- Playing ------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	var hero := player()
	fight.step(delta)
	if hero == null or plan == null or _leaving:
		return
	var at := to_local(hero.global_position)
	var room: int = plan.owner.get(cell_of(at), -1)
	if room < 0:
		return
	if room != here:
		here = room
		_views[room].show_room()
		_next_wave(room)
		for enemy in _views[room].enemies:
			enemy.wake()
		room_entered.emit(room)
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
func set_solid(cell: Vector2i) -> void:
	_walk.set_point_solid(cell, true)
	_fly.set_point_solid(cell, true)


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
	if plan.rooms[room].closes:
		Sounds.play("doors_open")
		if plan.places[room].key and plan.rooms[room].thing_at(plan.rooms[room].key_cell()) == null:
			add_child.call_deferred(_key(room))


func take_key(color: int) -> void:
	if not keys.has(color):
		keys.append(color)
	Sounds.play("key")
	message.emit("%s key" % DungeonPlace.KEY_NAMES[color])


## Called by the stairs.
func leave() -> void:
	if _leaving or is_fight(here):
		return
	_leaving = true
	Sounds.play("stairs")
	if def.next == "" or DungeonDef.read(def.next) == null:
		finished.emit()
	else:
		number = 0
		go_to.call_deferred(def.next)
