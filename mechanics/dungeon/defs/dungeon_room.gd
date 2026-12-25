@tool
class_name DungeonRoom
extends Resource
## One room, drawn cell by cell. The file name is its key: res://rooms/hall.tres -> "hall".
## The same room can stand in many dungeons, and more than once in the same one.
## Edited in the Dungeon screen of the editor.

const FOLDER := "res://rooms/"
## Side of a cell in the game, in pixels.
const CELL := 48
const NOTHING := " "
const FLOOR := "."
const WALL := "#"
const PIT := "~"
const SPIKES := "^"
## Looks like a wall, but the sword breaks it.
const CRACKED := "%"
const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Only a random dungeon looks at this: which part of it the room is good for.
enum Kind { NORMAL, START, TREASURE, GOAL }

const KIND_NAMES := ["Ordinary room", "First room", "Treasure room", "Last room"]

@export var name := "New room"
@export var kind := Kind.NORMAL
## The doors shut when the player comes in, and open when all enemies are dead.
@export var closes := false
## The cells, one text per row. "#" wall, "." floor, "~" pit, "^" spikes, "%" cracked wall, " " nothing.
@export var rows := PackedStringArray()
## Cells of the walls where another room can be joined. A door that leads nowhere becomes wall.
@export var doors: Array[Vector2i] = []
## DungeonThing
@export var things: Array[Resource] = []

## What explore() found out, so that it does not have to look again.
var _explored := {}


func id() -> String:
	return resource_path.get_file().get_basename()


static func read(key: String) -> DungeonRoom:
	var path := FOLDER + key + ".tres"
	return load(path) as DungeonRoom if key and ResourceLoader.exists(path) else null


static func all() -> Dictionary[String, DungeonRoom]:
	var result: Dictionary[String, DungeonRoom] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as DungeonRoom if file.ends_with(".tres") else null
			if def:
				result[file.get_basename()] = def
	return result


# --- Cells --------------------------------------------------------------------


func size() -> Vector2i:
	return Vector2i(rows[0].length() if rows else 0, rows.size())


func cell(at: Vector2i) -> String:
	if at.y < 0 or at.y >= rows.size() or at.x < 0 or at.x >= rows[at.y].length():
		return NOTHING
	return rows[at.y][at.x]


func set_cell(at: Vector2i, to: String) -> void:
	if at.y >= 0 and at.y < rows.size() and at.x >= 0 and at.x < rows[at.y].length():
		var row := rows[at.y]
		rows[at.y] = row.left(at.x) + to + row.substr(at.x + 1)


func is_floor(at: Vector2i) -> bool:
	return cell(at) in [FLOOR, SPIKES]


## All cells that are not empty.
func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != NOTHING:
				result.append(Vector2i(x, y))
	return result


## Which way does a door here lead out? ZERO: no door can be here.
func door_way(at: Vector2i) -> Vector2i:
	if cell(at) != WALL:
		return Vector2i.ZERO
	for way in WAYS:
		if is_floor(at - way) and cell(at + way) == NOTHING:
			return way
	return Vector2i.ZERO


func has_door(at: Vector2i) -> bool:
	return doors.has(at) and door_way(at) != Vector2i.ZERO


func thing_at(at: Vector2i) -> DungeonThing:
	for thing: DungeonThing in things:
		if thing and thing.at == at:
			return thing
	return null


func count(what: DungeonThing.Kind) -> int:
	return things.reduce(func(sum: int, thing: DungeonThing) -> int: return sum + int(thing != null and thing.kind == what), 0)


## Which way a hole in this wall shoots; ZERO: there is no floor beside it.
func arrow_way(at: Vector2i) -> Vector2i:
	for way: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if is_floor(at + way):
			return way
	return Vector2i.ZERO


## Where a key lies when the dungeon puts one in this room: in the chest, otherwise near the middle.
func key_cell() -> Vector2i:
	for thing: DungeonThing in things:
		if thing and thing.kind == DungeonThing.Kind.CHEST and thing.chance >= 1.0:
			return thing.at
	return free_cell(size() / 2)


## The nearest empty floor.
func free_cell(near: Vector2i) -> Vector2i:
	var best := near
	var closest := INF
	for at in cells():
		var far := Vector2(at).distance_squared_to(near)
		if cell(at) == FLOOR and thing_at(at) == null and far < closest:
			best = at
			closest = far
	return best


## The place of the player in the first room.
func start_cell() -> Vector2i:
	for thing: DungeonThing in things:
		if thing and thing.kind == DungeonThing.Kind.START:
			return thing.at
	return free_cell(size() / 2)


# --- Changing the shape -------------------------------------------------------


## Removes empty rows and columns at the edges, so that the room is as large as its cells.
func trim() -> void:
	var all_cells := cells()
	if all_cells.is_empty():
		return
	var area := Rect2i(all_cells[0], Vector2i.ONE)
	for at in all_cells:
		area = area.merge(Rect2i(at, Vector2i.ONE))
	set_area(area)


## Keeps this part; it may also be larger than the room.
func set_area(area: Rect2i) -> void:
	var made := PackedStringArray()
	for y in area.size.y:
		var row := ""
		for x in area.size.x:
			row += cell(area.position + Vector2i(x, y))
		made.append(row)
	rows = made
	_move_all(func(at: Vector2i) -> Vector2i: return at - area.position)


func flip() -> void:
	var wide := size().x
	for y in rows.size():
		rows[y] = rows[y].reverse()
	_move_all(func(at: Vector2i) -> Vector2i: return Vector2i(wide - 1 - at.x, at.y))


## A quarter to the right.
func turn() -> void:
	var before := size()
	var made := PackedStringArray()
	for y in before.x:
		var row := ""
		for x in before.y:
			row += cell(Vector2i(y, before.y - 1 - x))
		made.append(row)
	rows = made
	_move_all(func(at: Vector2i) -> Vector2i: return Vector2i(before.y - 1 - at.y, at.x))


func _move_all(move: Callable) -> void:
	var inside := Rect2i(Vector2i.ZERO, size())
	var kept: Array[Vector2i] = []
	for at in doors:
		if inside.has_point(move.call(at)):
			kept.append(move.call(at))
	doors = kept
	var kept_things: Array[Resource] = []
	for thing: DungeonThing in things:
		if thing and inside.has_point(move.call(thing.at)):
			thing.at = move.call(thing.at)
			kept_things.append(thing)
	things = kept_things


## Walls follow the floor: one around everything, and none that stands alone in the dark.
func fit_walls() -> void:
	var area := Rect2i(Vector2i.ZERO, size())
	for at in cells():
		if cell(at) != WALL:
			area = area.merge(Rect2i(at - Vector2i.ONE, Vector2i(3, 3)))
	if area != Rect2i(Vector2i.ZERO, size()):
		set_area(area)
	# Everything that can be reached from outside without touching a wall is nothing.
	var outside := {}
	var field := Rect2i(Vector2i.ZERO, size()).grow(1)
	var open: Array[Vector2i] = [field.position]
	while open:
		var at: Vector2i = open.pop_back()
		if outside.has(at) or not field.has_point(at) or not cell(at) in [WALL, NOTHING] or _touches_floor(at):
			continue
		outside[at] = true
		for way in WAYS:
			open.append(at + way)
	for y in rows.size():
		for x in rows[y].length():
			var at := Vector2i(x, y)
			if cell(at) in [WALL, NOTHING]:
				set_cell(at, NOTHING if outside.has(at) else WALL)


func _touches_floor(at: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not cell(at + Vector2i(x, y)) in [WALL, NOTHING]:
				return true
	return false


# --- Checks -------------------------------------------------------------------


## Everything that can be walked to from these cells. Cracked walls are broken, and a gate opens
## when all switches of its color have been reached.
func explore(from: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var gates := {}
	var switches := {}
	var solid := {}
	for thing: DungeonThing in things:
		if thing == null:
			continue
		if thing.kind == DungeonThing.Kind.GATE:
			gates[thing.at] = thing.circuit
		elif thing.kind == DungeonThing.Kind.SWITCH:
			switches.get_or_add(thing.circuit, []).append(thing.at)
		elif thing.kind == DungeonThing.Kind.PICTURE and thing.solid:
			solid[thing.at] = true
	var key := hash([rows, gates, switches, solid, from])
	if _explored.has(key):
		return _explored[key]
	var seen: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = from.duplicate()
	# Shut gates that have been reached.
	var waiting: Array[Vector2i] = []
	while open:
		while open:
			var at: Vector2i = open.pop_back()
			if seen.has(at) or solid.has(at) or not cell(at) in [FLOOR, SPIKES, CRACKED]:
				continue
			if gates.get(at, 0) > 0 and not _is_open(gates[at], switches, seen):
				if not waiting.has(at):
					waiting.append(at)
				continue
			seen[at] = true
			for way in WAYS:
				open.append(at + way)
		for at in waiting.duplicate():
			if _is_open(gates[at], switches, seen):
				waiting.erase(at)
				open.append(at)
	if _explored.size() > 200:
		_explored.clear()
	_explored[key] = seen
	return seen


static func _is_open(circuit: int, switches: Dictionary, seen: Dictionary[Vector2i, bool]) -> bool:
	return switches.has(circuit) and switches[circuit].all(func(at: Vector2i) -> bool: return seen.has(at))


## The floor right behind a door.
func behind(door: Vector2i) -> Vector2i:
	return door - door_way(door)


## [{text, at}]: what would go wrong in the game.
func problems() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var inside: Array[Vector2i] = []
	for at in doors:
		if door_way(at) == Vector2i.ZERO:
			result.append({"text": "A door is not on an outer wall any more.", "at": at})
		else:
			inside.append(at - door_way(at))
	if doors.is_empty():
		result.append({"text": "The room has no door, so it cannot be joined to another room.", "at": Vector2i(-1, -1)})
	for at in cells():
		if cell(at) != WALL and WAYS.any(func(way: Vector2i) -> bool: return cell(at + way) == NOTHING):
			result.append({"text": "There is a hole in the wall. Any change in the Dungeon screen closes it.", "at": at})
			break
	for thing: DungeonThing in things:
		if thing == null:
			continue
		var what: String = DungeonThing.KIND_NAMES[thing.kind]
		var enemy := EnemyDef.read(thing.enemy) if thing.kind == DungeonThing.Kind.ENEMY else null
		if thing.kind == DungeonThing.Kind.ENEMY:
			if enemy == null:
				result.append({"text": "The enemy \"%s\" does not exist." % thing.enemy, "at": thing.at})
				continue
			what = enemy.name
		if thing.kind == DungeonThing.Kind.CHEST and thing.gives.is_empty():
			result.append({"text": "The chest is empty.", "at": thing.at})
		match thing.kind:
			DungeonThing.Kind.TORCH, DungeonThing.Kind.PICTURE:
				if cell(thing.at) != NOTHING:
					continue
			DungeonThing.Kind.ARROWS:
				if cell(thing.at) != WALL or arrow_way(thing.at) == Vector2i.ZERO:
					result.append({"text": "Arrows have to come out of a wall beside the floor.", "at": thing.at})
				continue
			DungeonThing.Kind.SIGN:
				if thing.text.strip_edges() == "":
					result.append({"text": "Nothing is written on the sign.", "at": thing.at})
			DungeonThing.Kind.SWITCH:
				if not _has_circuit(DungeonThing.Kind.GATE, thing.circuit):
					result.append({"text": "The %s switch opens nothing; there is no gate of its color." % DungeonThing.CIRCUIT_NAMES[thing.circuit].to_lower(), "at": thing.at})
			DungeonThing.Kind.GATE:
				if thing.circuit == 0 and count(DungeonThing.Kind.ENEMY) == 0:
					result.append({"text": "The gate opens when all enemies are dead, but there is no enemy.", "at": thing.at})
				elif thing.circuit > 0 and not _has_circuit(DungeonThing.Kind.SWITCH, thing.circuit):
					result.append({"text": "The %s gate never opens; there is no switch of its color." % DungeonThing.CIRCUIT_NAMES[thing.circuit].to_lower(), "at": thing.at})
					continue
		if not is_floor(thing.at) and not (enemy and enemy.flies and cell(thing.at) == PIT):
			result.append({"text": "%s is not standing on the floor." % what, "at": thing.at})
		elif enemy == null or not enemy.flies:
			inside.append(thing.at)
			if enemy and thing.wave <= 1 and (enemy.touch_damage > 0 or not enemy.attacks.is_empty()):
				for door in doors:
					if door_way(door) and Vector2(behind(door)).distance_to(thing.at) < 1.2:
						result.append({"text": "%s stands right behind a door; the player has no chance to see it first." % what, "at": thing.at})
						break
	if closes and count(DungeonThing.Kind.ENEMY) == 0:
		result.append({"text": "The doors should shut until the enemies are dead, but there is no enemy.", "at": Vector2i(-1, -1)})
	if inside:
		# With gates it can depend on the door one comes in by; then all doors together have to do.
		var from: Array[Vector2i] = [inside[0]]
		if count(DungeonThing.Kind.GATE) and doors:
			from = inside.slice(0, doors.filter(func(at: Vector2i) -> bool: return door_way(at) != Vector2i.ZERO).size())
		var seen := explore(from)
		for at in inside:
			if not seen.has(at) and is_floor(at):
				result.append({"text": "It cannot be reached; walls, pits or a gate are in the way.", "at": at})
				break
	return result


func _has_circuit(kind: DungeonThing.Kind, circuit: int) -> bool:
	return things.any(func(thing: DungeonThing) -> bool: return thing != null and thing.kind == kind and thing.circuit == circuit)


## The enemies of each wave: [[EnemyDef, ...], ...]. Those that are not always there count as there.
func waves() -> Array[Array]:
	var by_wave := {}
	for thing: DungeonThing in things:
		var enemy := EnemyDef.read(thing.enemy) if thing and thing.kind == DungeonThing.Kind.ENEMY else null
		if enemy:
			by_wave.get_or_add(thing.wave, []).append(enemy)
	var numbers := by_wave.keys()
	numbers.sort()
	var result: Array[Array] = []
	for number: int in numbers:
		result.append(by_wave[number])
	return result
