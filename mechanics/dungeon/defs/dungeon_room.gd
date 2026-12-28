@tool
class_name DungeonRoom
extends MadeThing
## One room, drawn cell by cell. The file name is its key: res://rooms/hall.tres -> "hall".
## The same room can stand in many dungeons, and more than once in the same one.
## Edited in the Dungeon screen of the editor. What the cells and things do is in DungeonLists.

const FOLDER := "res://rooms/"
## Side of a cell in the game, in pixels.
const CELL := 48
## Keys of DungeonLists.CELLS the code asks for by name. Nothing: the dark around the room.
const NOTHING := ""
const FLOOR := "floor"
const WALL := "wall"
const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Files of the first version kept a number.
const OLD_KINDS := ["normal", "start", "treasure", "goal"]
const LEVELS := 5

@export var name := "New room"
## Key of DungeonLists.ROOM_KINDS; random dungeons look at it.
@export_storage var kind: Variant = "normal":
	set(to):
		kind = OLD_KINDS[clampi(to, 0, OLD_KINDS.size() - 1)] if to is int else str(to)
## How hard it is, 1 to 5; 0: not said. Random dungeons can keep the hard ones for later.
@export_range(0, 5, 1) var level := 0
## The doors shut when the player comes in, and open when all enemies are dead.
@export var closes := false
## Written when the player comes in for the first time.
@export var says := ""
## Changes when all enemies are dead (or when the player comes in, if there are none).
@export var gives: Array[ValueChange] = []
## Key of DungeonLists.LOOKS; "": like the rest of the dungeon.
@export var look := ""
## The cells, one text per row, one character per cell. " " is nothing; the others are in the legend.
@export var rows := PackedStringArray()
## Character -> key of DungeonLists.CELLS.
@export_storage var legend: Dictionary:
	get:
		var all := {}
		for row in rows:
			for sign in row:
				if sign != " " and not all.has(sign):
					all[sign] = key_of(sign)
		return all
	set(to):
		_names = {}
		_names.merge(to)
		_explored.clear()
## Cells of the walls where another room can be joined. A door that leads nowhere becomes wall.
@export var doors: Array[Vector2i] = []
## DungeonThing
@export var things: Array[Resource] = []

var _names := {}
## What explore() found out, so that it does not have to look again.
var _explored := {}


static func read(key: String) -> DungeonRoom:
	return MadeLists.thing_at(FOLDER + key + ".tres") as DungeonRoom if key else null


static func all() -> Dictionary[String, DungeonRoom]:
	var result: Dictionary[String, DungeonRoom] = {}
	var found := MadeLists.things_in(FOLDER)
	for key: String in found:
		if found[key] is DungeonRoom:
			result[key] = found[key]
	return result


# --- Cells --------------------------------------------------------------------


func size() -> Vector2i:
	return Vector2i(rows[0].length() if rows else 0, rows.size())


## What this character stands for: a key of DungeonLists.CELLS.
func key_of(sign: String) -> String:
	return NOTHING if sign == " " else _names.get(sign, DungeonLists.SIGNS.get(sign, FLOOR))


## The character for a kind of cell; a new one if the room did not have it yet.
func sign_of(key: String) -> String:
	if key == NOTHING:
		return " "
	for sign: String in _names:
		if _names[sign] == key:
			return sign
	for sign: String in DungeonLists.SIGNS:
		if DungeonLists.SIGNS[sign] == key and not _names.has(sign):
			return sign
	for sign in DungeonLists.MORE_SIGNS:
		if not _names.has(sign):
			_names[sign] = key
			return sign
	return "."


## Key of DungeonLists.CELLS; "": nothing.
func cell(at: Vector2i) -> String:
	return key_of(sign_at(at))


func sign_at(at: Vector2i) -> String:
	if at.y < 0 or at.y >= rows.size() or at.x < 0 or at.x >= rows[at.y].length():
		return " "
	return rows[at.y][at.x]


func set_cell(at: Vector2i, to: String) -> void:
	_put(at, sign_of(to))


func _put(at: Vector2i, sign: String) -> void:
	if at.y >= 0 and at.y < rows.size() and at.x >= 0 and at.x < rows[at.y].length():
		var row := rows[at.y]
		rows[at.y] = row.left(at.x) + sign + row.substr(at.x + 1)


## Can one walk here?
func is_floor(at: Vector2i) -> bool:
	var key := cell(at)
	return key != NOTHING and DungeonLists.cell(key)["walkable"]


## Is nothing in the way here, and nothing that hurts?
func is_safe(at: Vector2i) -> bool:
	var key := cell(at)
	return key != NOTHING and DungeonLists.cell(key)["safe"]


## All cells that are not empty.
func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != " ":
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


## Things that do this: count("enemy")
func count(does: String) -> int:
	return things.reduce(func(sum: int, thing: DungeonThing) -> int: return sum + int(thing != null and thing.does() == does), 0)


## Which way a hole in this wall shoots; ZERO: there is no floor beside it.
func arrow_way(at: Vector2i) -> Vector2i:
	for way: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if is_floor(at + way):
			return way
	return Vector2i.ZERO


## Where a key lies when the dungeon puts one in this room: in the chest, otherwise near the middle.
func key_cell() -> Vector2i:
	for thing: DungeonThing in things:
		if thing and thing.does() == "chest" and thing.chance >= 1.0:
			return thing.at
	return free_cell(size() / 2)


## The nearest empty floor.
func free_cell(near: Vector2i) -> Vector2i:
	var best := near
	var closest := INF
	for at in cells():
		var far := Vector2(at).distance_squared_to(near)
		if far < closest and is_safe(at) and thing_at(at) == null:
			best = at
			closest = far
	return best


## The place of the player in the first room.
func start_cell() -> Vector2i:
	for thing: DungeonThing in things:
		if thing and thing.does() == "start":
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
			row += sign_at(area.position + Vector2i(x, y))
		made.append(row)
	rows = made
	_move_all(func(at: Vector2i) -> Vector2i: return at - area.position)


func flip() -> void:
	var wide := size().x
	for y in rows.size():
		rows[y] = rows[y].reverse()
	_swap("after_flip")
	for thing: DungeonThing in things:
		if thing:
			thing.flipped = not thing.flipped
	_move_all(func(at: Vector2i) -> Vector2i: return Vector2i(wide - 1 - at.x, at.y))


## A quarter to the right.
func turn() -> void:
	var before := size()
	var made := PackedStringArray()
	for y in before.x:
		var row := ""
		for x in before.y:
			row += sign_at(Vector2i(y, before.y - 1 - x))
		made.append(row)
	rows = made
	_swap("after_turn")
	_move_all(func(at: Vector2i) -> Vector2i: return Vector2i(before.y - 1 - at.y, at.x))


## What points somewhere points somewhere else now.
func _swap(column: String) -> void:
	var others := {}
	var all := legend
	for sign: String in all:
		var other: String = DungeonLists.cell(all[sign])[column]
		if other:
			others[sign] = sign_of(other)
	if others.is_empty():
		return
	for y in rows.size():
		var row := ""
		for sign in rows[y]:
			row += others.get(sign, sign)
		rows[y] = row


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


## Everything that can be walked to from these cells. Walls that can be broken are broken, and a gate opens
## when all switches of its color have been reached.
func explore(from: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var gates := {}
	var switches := {}
	var solid := {}
	var portals := {}
	for thing: DungeonThing in things:
		if thing == null:
			continue
		match thing.does():
			"gate":
				gates[thing.at] = thing.circuit
			"switch":
				switches.get_or_add(thing.circuit, []).append(thing.at)
			"carry":
				portals.get_or_add(thing.circuit, []).append(thing.at)
			"breaks":
				pass
			_:
				if thing.is_solid():
					solid[thing.at] = true
	var free := {" ": false}
	for sign in legend:
		var rules := DungeonLists.cell(key_of(sign))
		free[sign] = rules["walkable"] or rules["opens"]
	var key := hash([rows, free, gates, switches, solid, portals, from])
	if _explored.has(key):
		return _explored[key]
	var seen: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = from.duplicate()
	# Shut gates that have been reached.
	var waiting: Array[Vector2i] = []
	while open:
		while open:
			var at: Vector2i = open.pop_back()
			if seen.has(at) or solid.has(at) or not free[sign_at(at)]:
				continue
			if gates.has(at) and not _is_open(gates[at], switches, seen):
				if not waiting.has(at):
					waiting.append(at)
				continue
			seen[at] = true
			for way in WAYS:
				open.append(at + way)
			for circuit: String in portals:
				if portals[circuit].has(at):
					open.append_array(portals[circuit])
		for at in waiting.duplicate():
			if _is_open(gates[at], switches, seen):
				waiting.erase(at)
				open.append(at)
	if _explored.size() > 200:
		_explored.clear()
	_explored[key] = seen
	return seen


## Can the player get to this cell from these? Something that stands in the way is reached from beside it.
func gets_to(from: Array[Vector2i], to: Vector2i) -> bool:
	var seen := explore(from)
	if seen.has(to):
		return true
	var thing := thing_at(to)
	return thing != null and thing.is_solid() and WAYS.any(func(way: Vector2i) -> bool: return seen.has(to + way))


static func _is_open(circuit: String, switches: Dictionary, seen: Dictionary[Vector2i, bool]) -> bool:
	var when: String = DungeonLists.whole(DungeonLists.CIRCUITS, circuit)["when"]
	if when == "dead":
		return true
	if not switches.has(circuit):
		return false
	var reached := func(at: Vector2i) -> bool: return seen.has(at)
	return switches[circuit].any(reached) if when == "one" else switches[circuit].all(reached)


## The floor right behind a door.
func behind(door: Vector2i) -> Vector2i:
	return door - door_way(door)


## [{text, at}]: what would go wrong in the game.
func problems() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var tell := func(check: String, text: String, at := Vector2i(-1, -1)) -> void:
		if DungeonLists.is_checked(check):
			result.append({"text": text, "at": at})
	var inside: Array[Vector2i] = []
	for at in doors:
		if door_way(at) == Vector2i.ZERO:
			tell.call("door_lost", "A door is not on an outer wall any more.", at)
		else:
			inside.append(at - door_way(at))
	if doors.is_empty():
		tell.call("no_door", "The room has no door, so it cannot be joined to another room.")
	for at in cells():
		if cell(at) != WALL and WAYS.any(func(way: Vector2i) -> bool: return cell(at + way) == NOTHING):
			tell.call("hole", "There is a hole in the wall. Any change in the Dungeon screen closes it.", at)
			break
	var used := legend
	for sign: String in used:
		if not MadeLists.has(DungeonLists.CELLS, used[sign]):
			tell.call("missing", "\"%s\" is not a kind of floor any more; it counts as plain floor." % used[sign])
	for thing: DungeonThing in things:
		if thing == null:
			continue
		if not MadeLists.has(DungeonLists.THINGS, thing.kind):
			tell.call("missing", "\"%s\" is not a kind of thing any more." % thing.kind, thing.at)
			continue
		var rules := thing.rules()
		var what := thing.title()
		var does := thing.does()
		var enemy := EnemyDef.read(thing.enemy) if does == "enemy" else null
		if does == "enemy":
			if enemy == null:
				tell.call("missing", "The enemy \"%s\" does not exist." % thing.enemy, thing.at)
				continue
			what = enemy.name
		if does == "chest" and thing.gives.is_empty():
			tell.call("empty", "The %s is empty." % what.to_lower(), thing.at)
		if rules["where"] == "any" and cell(thing.at) != NOTHING:
			continue
		if rules["where"] == "wall":
			if cell(thing.at) != WALL or arrow_way(thing.at) == Vector2i.ZERO:
				tell.call("place", "%s: it has to be in a wall beside the floor." % what, thing.at)
			continue
		var color := MadeLists.title(DungeonLists.CIRCUITS, thing.circuit).to_lower()
		match does:
			"sign":
				if thing.text.strip_edges() == "":
					tell.call("no_text", "Nothing is written on the sign.", thing.at)
			"switch":
				if not _has_circuit("gate", thing.circuit):
					tell.call("alone", "The %s switch opens nothing; there is no gate of its color." % color, thing.at)
			"carry":
				if things.filter(func(other: DungeonThing) -> bool: return other != null and other.does() == "carry" and other.circuit == thing.circuit).size() < 2:
					tell.call("alone", "%s: there is no second one of its color, so it leads nowhere." % what, thing.at)
			"gate":
				if DungeonLists.whole(DungeonLists.CIRCUITS, thing.circuit)["when"] == "dead":
					if count("enemy") == 0:
						tell.call("alone", "The gate opens when all enemies are dead, but there is no enemy.", thing.at)
				elif not _has_circuit("switch", thing.circuit):
					tell.call("alone", "The %s gate never opens; there is no switch of its color." % color, thing.at)
					continue
		if not is_floor(thing.at) and not (enemy and enemy.flies and cell(thing.at) != NOTHING and DungeonLists.cell(cell(thing.at))["blocks"] != "all"):
			tell.call("place", "%s is not standing on the floor." % what, thing.at)
		elif enemy == null or not enemy.flies:
			inside.append(thing.at)
			if enemy and thing.wave <= 1 and (enemy.touch_damage > 0 or not enemy.attacks.is_empty()):
				for door in doors:
					if door_way(door) and Vector2(behind(door)).distance_to(thing.at) < DungeonLists.limit("near_door"):
						tell.call("near_door", "%s stands right behind a door; the player has no chance to see it first." % what, thing.at)
						break
	if closes and count("enemy") == 0:
		tell.call("closes", "The doors should shut until the enemies are dead, but there is no enemy.")
	if inside:
		# With gates it can depend on the door one comes in by; then all doors together have to do.
		var from: Array[Vector2i] = [inside[0]]
		if count("gate") and doors:
			from = inside.slice(0, doors.filter(func(at: Vector2i) -> bool: return door_way(at) != Vector2i.ZERO).size())
		for at in inside:
			if is_floor(at) and not gets_to(from, at):
				tell.call("reach", "It cannot be reached; walls, pits or a gate are in the way.", at)
				break
	return result


func _has_circuit(does: String, circuit: String) -> bool:
	return things.any(func(thing: DungeonThing) -> bool: return thing != null and thing.does() == does and thing.circuit == circuit)


## The enemies of each wave: [[EnemyDef, ...], ...]. Those that are not always there count as there.
func waves() -> Array[Array]:
	var by_wave := {}
	for thing: DungeonThing in things:
		var enemy := EnemyDef.read(thing.enemy) if thing and thing.does() == "enemy" else null
		if enemy:
			by_wave.get_or_add(thing.wave, []).append(enemy)
	var numbers := by_wave.keys()
	numbers.sort()
	var result: Array[Array] = []
	for number: int in numbers:
		result.append(by_wave[number])
	return result
