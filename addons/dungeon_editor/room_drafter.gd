@tool
extends RefCounted
## Thinks up rooms: a shape, doors, pillars, pits, traps, chests, pots, torches, a gate with its switch.
## Every step looks whether all doors and things can still be reached and is taken back if not.
## Enemies come afterwards (room_fitter.gd), because they have to be fought to know how hard they are.

const Starters = preload("starters.gd")
const Q := DungeonRoom.FLOOR
const TRIES := 12
## These kinds of things a room can have only once.
const ONCE := ["start", "stairs"]

var room: DungeonRoom
var dice := RandomNumberGenerator.new()
## Everything as in DungeonLists.ROOM_RECIPES.
var rules := {}
## Things are put on both sides at once.
var is_even := false

## Cells nothing may be put on: right behind the doors.
var _kept := {}


## recipe: a whole record of DungeonLists.ROOM_RECIPES, maybe changed. The same number makes the same room.
static func make(recipe: Dictionary, number: int, title := "") -> DungeonRoom:
	var best: DungeonRoom
	for again in TRIES:
		var one := new()
		one.rules = recipe
		one.dice.seed = hash([number, again])
		one._draw_plan()
		one.furnish()
		one.room.name = title if title else recipe["name"]
		if best == null:
			best = one.room
		# A room without enemies that shuts its doors is not finished yet.
		var shuts := one.room.closes
		one.room.closes = false
		var bad := one.room.problems()
		one.room.closes = shuts
		if bad.is_empty():
			return one.room
	return best


## For a room that is there already. plan: also pillars, pits and traps.
static func into(there: DungeonRoom, recipe: Dictionary, number: int, plan := false) -> void:
	var one := new()
	one.room = there
	one.rules = recipe
	one.dice.seed = hash(number)
	one.is_even = one.dice.randf() * 100.0 < recipe["even"]
	one.furnish(plan)


func _draw_plan() -> void:
	room = DungeonRoom.new()
	is_even = dice.randf() * 100.0 < rules["even"]
	var shapes: Array = rules["shapes"].filter(func(key: String) -> bool: return MadeLists.has(DungeonLists.SHAPES, key))
	if shapes.is_empty():
		shapes = MadeLists.records(DungeonLists.SHAPES).keys()
	var rows: Array = MadeLists.record(DungeonLists.SHAPES, _one_of(shapes)).get("rows", ["       ", "       ", "       ", "       "]) if shapes else ["       ", "       ", "       ", "       "]
	var wide := _between("wide")
	var high := _between("high")
	var made := PackedStringArray()
	for y in high:
		var from: String = rows[mini(y * rows.size() / high, rows.size() - 1)]
		var row := ""
		for x in wide:
			row += "." if from[mini(x * from.length() / wide, from.length() - 1)] == " " else " "
		made.append(row)
	room.rows = made
	room.fit_walls()
	room.kind = rules["room_kind"]
	room.closes = rules["closes"]
	var ways := DungeonRoom.WAYS.duplicate()
	_shuffle(ways)
	for way in ways.slice(0, _between("doors")):
		var at := outer_door(room, way, 0.0 if is_even else dice.randf_range(-0.3, 0.3))
		if at.x >= 0:
			room.doors.append(at)


## The best cell for a door on this side; aside: -0.5 to 0.5, how far from the middle.
static func outer_door(of: DungeonRoom, way: Vector2i, aside := 0.0) -> Vector2i:
	var middle := Vector2(of.size()) / 2.0 - Vector2(0.5, 0.5) + Vector2(of.size()) * Vector2(way.abs().y, way.abs().x) * aside
	var best := Vector2i(-1, -1)
	var closest := INF
	for at in of.cells():
		if of.door_way(at) != way or not _is_outer(of, at, way):
			continue
		var far := absf((Vector2(at) - middle).dot(Vector2(way).orthogonal()))
		if far < closest - 0.01:
			closest = far
			best = at
	return best


static func _is_outer(of: DungeonRoom, at: Vector2i, way: Vector2i) -> bool:
	var next := at + way
	while Rect2i(Vector2i.ZERO, of.size()).has_point(next):
		if of.cell(next) != DungeonRoom.NOTHING:
			return false
		next += way
	return true


## Everything inside the walls. plan: pillars, pits and traps as well.
func furnish(plan := true) -> void:
	_kept.clear()
	for door in room.doors:
		if room.door_way(door):
			for y in range(-1, 2):
				for x in range(-1, 2):
					_kept[room.behind(door) + Vector2i(x, y)] = true
	var middle: Array = rules["things"].filter(func(key: String) -> bool: return MadeLists.has(DungeonLists.THINGS, key))
	if plan and rules["puzzle"]:
		_put_puzzle(middle)
	if plan and dice.randf() * 100.0 < rules["pillars"]:
		_put_pillars()
	for key: String in middle:
		_put_wanted(key)
	if plan:
		_put_floor([rules["hole"]], rules["holes"], true)
		_put_floor(rules["trap"], rules["traps"], false)
	_put_torches()
	var pots: Array = rules["pot"].filter(func(key: String) -> bool: return MadeLists.has(DungeonLists.THINGS, key))
	for i in _between("pots") if pots else 0:
		_put_thing(_one_of(pots), _spot("corner"))
	decorate(_between("decor"))


func _put_pillars() -> void:
	var size := room.size()
	var inside := size - Vector2i(2, 2)
	var spots: Array[Vector2i] = []
	match dice.randi_range(0, 3):
		0:
			# One in each quarter.
			var by := Vector2i(maxi(roundi(inside.x * 0.25), 1), maxi(roundi(inside.y * 0.25), 1))
			spots = [Vector2i(1, 1) + by, Vector2i(size.x - 2 - by.x, 1 + by.y), Vector2i(1 + by.x, size.y - 2 - by.y), size - Vector2i(2, 2) - by]
		1:
			# A block in the middle.
			for y in range(size.y / 2 - (1 if inside.y > 6 else 0), size.y / 2 + 1):
				for x in range(size.x / 2 - 1, size.x / 2 + 1 + size.x % 2):
					spots.append(Vector2i(x, y))
		2:
			# Two short walls.
			var column := maxi(roundi(inside.x * 0.3), 2)
			for y in range(3, size.y - 3):
				spots.append(Vector2i(column, y))
				spots.append(Vector2i(size.x - 1 - column, y))
		3:
			# A row of columns.
			for x in range(3, size.x - 2, 3):
				spots.append(Vector2i(x, size.y / 2))
	for at in spots:
		_change(at, DungeonRoom.WALL)


## Pits and traps in patches. solid: one cannot walk there.
func _put_floor(kinds: Array, share: float, solid: bool) -> void:
	kinds = kinds.filter(func(key: String) -> bool: return MadeLists.has(DungeonLists.CELLS, key))
	var free := room.cells().filter(func(at: Vector2i) -> bool: return room.cell(at) == Q)
	var left := roundi(free.size() * share / 100.0)
	for patch in 60:
		if left <= 0 or kinds.is_empty() or free.is_empty():
			return
		var kind: String = _one_of(kinds)
		var at: Vector2i = _one_of(free)
		var long := dice.randi_range(2, 7) if solid else dice.randi_range(1, 5)
		# Traps lie in lines, pits in patches.
		var way := DungeonRoom.WAYS[dice.randi_range(0, 3)]
		for i in long:
			if left > 0:
				left -= _change(at, kind)
			at += way
			if solid and dice.randf() < 0.45:
				way = DungeonRoom.WAYS[dice.randi_range(0, 3)]


## A chest between two walls, a gate before it, and the switch for the gate far away.
func _put_puzzle(things: Array) -> void:
	var gates := DungeonLists.things_that("gate")
	var switches := DungeonLists.things_that("switch")
	var colors := MadeLists.records(DungeonLists.CIRCUITS).keys().filter(func(key: String) -> bool: return DungeonLists.whole(DungeonLists.CIRCUITS, key)["when"] != "dead")
	var chests := things.filter(func(key: String) -> bool: return DungeonLists.thing(key)["does"] == "chest")
	if chests.is_empty():
		chests = DungeonLists.things_that("chest").slice(0, 1)
	if gates.is_empty() or switches.is_empty() or colors.is_empty() or chests.is_empty():
		return
	var spots: Array[Array] = []
	for at in room.cells():
		for way in DungeonRoom.WAYS:
			var side := Vector2i(way.y, way.x)
			if room.cell(at) == Q and room.cell(at - way) == DungeonRoom.WALL and room.cell(at + way) == Q and room.cell(at + way * 2) == Q \
					and [at, at + side, at - side, at + way].all(func(cell: Vector2i) -> bool: return not _kept.has(cell) and room.thing_at(cell) == null) \
					and not room.doors.has(at - way) and not room.doors.has(at + side - way) and not room.doors.has(at - side - way):
				spots.append([at, way, side])
	_shuffle(spots)
	for spot: Array in spots:
		var at: Vector2i = spot[0]
		var before := room.rows.duplicate()
		var count := room.things.size()
		room.set_cell(at + spot[2], DungeonRoom.WALL)
		room.set_cell(at - spot[2], DungeonRoom.WALL)
		var color: String = _one_of(colors)
		_put_thing(chests[0], at)
		_put_thing(gates[0], at + spot[1], {"circuit": color})
		# As far from the gate as there is room.
		var free := room.cells().filter(func(cell: Vector2i) -> bool: return _is_free(cell))
		free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(at) > b.distance_squared_to(at))
		if free:
			_put_thing(_one_of(switches), free[dice.randi_range(0, mini(free.size() - 1, 2))], {"circuit": color})
		if free and room.things.size() == count + 3 and _is_whole():
			things.erase(chests[0])
			for cell: Vector2i in [at, at + spot[1], at + spot[1] * 2]:
				_kept[cell] = true
			return
		room.rows = before
		room.things.resize(count)


## The chest, the stairs, the start: one each where it fits.
func _put_wanted(key: String) -> void:
	var kind := DungeonLists.thing(key)
	if kind["does"] in ONCE and room.count(kind["does"]) or kind["does"] == "enemy":
		return
	if kind["where"] == "wall":
		var walls := room.cells().filter(func(at: Vector2i) -> bool: return room.cell(at) == DungeonRoom.WALL and room.arrow_way(at) != Vector2i.ZERO and not room.doors.has(at) and room.thing_at(at) == null)
		for i in mini(dice.randi_range(1, 3), walls.size()):
			var at: Vector2i = _one_of(walls)
			walls.erase(at)
			_put_thing(key, at)
		return
	if kind["does"] == "carry":
		var colors := MadeLists.records(DungeonLists.CIRCUITS).keys()
		var color: String = _one_of(colors)
		_put_thing(key, _spot("corner"), {"circuit": color})
		_put_thing(key, _spot("corner"), {"circuit": color})
		return
	_put_thing(key, _far_from_doors() if kind["does"] == "stairs" else _spot("middle"))


func _far_from_doors() -> Vector2i:
	var best := Vector2i(-1, -1)
	var most := -1.0
	for at in room.cells():
		if not _is_free(at):
			continue
		var far := INF
		for door in room.doors:
			far = minf(far, Vector2(door).distance_to(at))
		if room.doors.is_empty():
			far = 0.0
		if far > most:
			most = far
			best = at
	return best


func _put_torches() -> void:
	var apart: int = rules["torches"]
	if apart <= 0 or not MadeLists.has(DungeonLists.THINGS, rules["torch"]):
		return
	var walls := room.cells().filter(func(at: Vector2i) -> bool: return room.cell(at) == DungeonRoom.WALL and room.is_floor(at + Vector2i.DOWN) and not room.doors.has(at) and room.thing_at(at) == null)
	if DungeonLists.thing(rules["torch"])["where"] == "floor":
		walls = room.cells().filter(func(at: Vector2i) -> bool: return _is_free(at) and room.cell(at + Vector2i.UP) == DungeonRoom.WALL)
	walls.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return absf(a.x - room.size().x / 2.0 + 0.5) > absf(b.x - room.size().x / 2.0 + 0.5) if a.x != b.x else a.y < b.y)
	var hung: Array[Vector2i] = []
	for thing: DungeonThing in room.things:
		if thing and thing.kind == rules["torch"]:
			hung.append(thing.at)
	for at: Vector2i in walls:
		if hung.all(func(other: Vector2i) -> bool: return Vector2(other).distance_to(at) >= apart):
			_put_thing(rules["torch"], at)
			hung.append(at)


## Puts this many pieces of decoration into the room, those that fit its look.
func decorate(count: int, look := "") -> void:
	if look == "":
		look = rules.get("look", "stone")
	var able := {}
	for key: String in MadeLists.records(DungeonLists.DECOR):
		var one := DungeonLists.whole(DungeonLists.DECOR, key)
		if one["picture"] and one["often"] > 0.0 and (one["looks"].is_empty() or one["looks"].has(look)):
			able[key] = one
	var kinds := DungeonLists.things_that("picture")
	if able.is_empty() or kinds.is_empty():
		return
	for i in count:
		var sum := 0.0
		for key: String in able:
			sum += able[key]["often"]
		var at := dice.randf() * sum
		for key: String in able:
			at -= able[key]["often"]
			if at <= 0.0:
				var one: Dictionary = able[key]
				_put_thing(kinds[0], _spot(one["place"]), {"picture": one["picture"], "tall": one["tall"], "solid": one["solid"], "flat": one["flat"], "flipped": dice.randf() < 0.5})
				break


# --- Small helpers ------------------------------------------------------------


## A free cell: in a corner, along the walls, in the middle, on the upper wall or anywhere. (-1, -1): there is none.
func _spot(place: String) -> Vector2i:
	var free: Array[Vector2i] = []
	var best: Array[Vector2i] = []
	for at in room.cells():
		if place == "wall":
			if room.cell(at) == DungeonRoom.WALL and room.is_floor(at + Vector2i.DOWN) and not room.doors.has(at) and room.thing_at(at) == null:
				best.append(at)
			continue
		if not _is_free(at):
			continue
		free.append(at)
		var walls := DungeonRoom.WAYS.filter(func(way: Vector2i) -> bool: return room.cell(at + way) == DungeonRoom.WALL).size()
		if place == "corner" and walls >= 2 or place == "edge" and walls >= 1:
			best.append(at)
	if place == "middle" and free:
		var middle := Vector2(room.size() - Vector2i.ONE) / 2.0
		free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return middle.distance_squared_to(a) < middle.distance_squared_to(b))
		return free[0]
	if best:
		return _one_of(best)
	return _one_of(free) if free and place != "wall" else Vector2i(-1, -1)


func _is_free(at: Vector2i) -> bool:
	return room.is_safe(at) and room.thing_at(at) == null and not _kept.has(at)


## Adds a thing if it fits there; what stands in the way must leave a way around it.
func _put_thing(key: String, at: Vector2i, with := {}) -> void:
	if at.x < 0 or room.thing_at(at):
		return
	var made := DungeonThing.new()
	made.kind = key
	made.at = at
	for property: String in with:
		made.set(property, with[property])
	Starters.start_with(made)
	room.things.append(made)
	if made.is_solid() and not _is_whole():
		room.things.erase(made)


## Changes a cell (and its twin) if everything can still be reached; returns how many were changed.
func _change(at: Vector2i, kind: String) -> int:
	var cells: Array[Vector2i] = [at]
	if is_even and at.x != room.size().x - 1 - at.x:
		cells.append(Vector2i(room.size().x - 1 - at.x, at.y))
	for cell in cells:
		if room.cell(cell) != Q or _kept.has(cell) or room.thing_at(cell):
			return 0
	for cell in cells:
		# Things hanging on the wall above keep their floor.
		room.set_cell(cell, kind)
	if not DungeonLists.cell(kind)["walkable"] and not _is_whole():
		for cell in cells:
			room.set_cell(cell, Q)
		return 0
	return cells.size()


## Is every piece of floor joined to every other one?
func _is_whole() -> bool:
	var floors := room.cells().filter(func(at: Vector2i) -> bool: return room.is_floor(at))
	if floors.is_empty():
		return false
	var from: Array[Vector2i] = [floors[0]]
	for door in room.doors:
		if room.door_way(door):
			from = [room.behind(door)]
			break
	for at: Vector2i in floors:
		if not room.gets_to(from, at):
			return false
	return true


func _between(what: String) -> int:
	return dice.randi_range(int(rules[what + "_from"]), maxi(int(rules[what + "_to"]), int(rules[what + "_from"])))


func _one_of(list: Array) -> Variant:
	return list[dice.randi_range(0, list.size() - 1)]


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := dice.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[other]
		list[other] = kept
