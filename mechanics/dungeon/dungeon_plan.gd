@tool
class_name DungeonPlan
extends RefCounted
## Looks at placed rooms: which doors meet, what can be reached with which keys, and what is wrong.

var places: Array[DungeonPlace] = []
## The room of each place; null if its file is gone.
var rooms: Array[DungeonRoom] = []
## Doors that meet: {a, b: numbers of the places, door_a, door_b: cells in their rooms, lock}
var joints: Array[Dictionary] = []
## Cell of the dungeon -> number of its place.
var owner: Dictionary[Vector2i, int] = {}
## [a, b] standing on top of each other.
var overlaps: Array[Vector2i] = []
## Number of the place the player starts in; -1: none.
var start := -1
## Rooms to walk through until this one; -1: it cannot be reached.
var steps := PackedInt32Array()
var shelf: RoomShelf


func _init(of: Array[DungeonPlace], from: RoomShelf = null) -> void:
	places = of
	shelf = from if from else RoomShelf.new()
	for i in places.size():
		var room := shelf.of(places[i])
		rooms.append(room)
		if room == null:
			continue
		if start < 0 and room.count("start"):
			start = i
		for cell in shelf.cells(room):
			var at := places[i].at + cell
			if owner.has(at):
				var pair := Vector2i(owner[at], i)
				if not overlaps.has(pair):
					overlaps.append(pair)
			else:
				owner[at] = i
	if start < 0 and places:
		start = rooms.find_custom(func(room: DungeonRoom) -> bool: return room != null)
	_find_joints()
	_walk()


func _find_joints() -> void:
	for a in places.size():
		if rooms[a] == null:
			continue
		var ways := shelf.ways(rooms[a])
		for door: Vector2i in ways:
			var way: Vector2i = ways[door]
			# Looking only right and down finds each pair once.
			if way != Vector2i.RIGHT and way != Vector2i.DOWN:
				continue
			var there := places[a].at + door + way
			var b: int = owner.get(there, -1)
			if b < 0 or b == a:
				continue
			var other := there - places[b].at
			if shelf.ways(rooms[b]).get(other, Vector2i.ZERO) == -way:
				joints.append({"a": a, "b": b, "door_a": door, "door_b": other,
					"lock": places[a].locks[door] if places[a].locks.get(door) else places[b].locks.get(other, "")})


## Only what a key opens stops somebody who has the time to look for everything else.
static func _is_open(lock: String, keys: Dictionary) -> bool:
	return lock == "" or keys.has(lock) or DungeonLists.lock(lock)["opens"] != "key"


## Walks through the dungeon like a player who picks up every key and steps on every switch.
func _walk() -> void:
	steps.resize(places.size())
	steps.fill(-1)
	if start < 0:
		return
	var keys := {}
	# Where the player can come into each room.
	var entries: Array[Array] = []
	for place in places:
		entries.append([] as Array[Vector2i])
	entries[start].append(rooms[start].start_cell())
	steps[start] = 0
	var moved := true
	while moved:
		moved = false
		for i in places.size():
			if places[i].key and not keys.has(places[i].key) and entries[i] and rooms[i].gets_to(entries[i], rooms[i].key_cell()):
				keys[places[i].key] = true
				moved = true
		for joint in joints:
			if not _is_open(joint["lock"], keys):
				continue
			for pair: Array in [[joint["a"], joint["door_a"], joint["b"], joint["door_b"]], [joint["b"], joint["door_b"], joint["a"], joint["door_a"]]]:
				var from: int = pair[0]
				var to: int = pair[2]
				if steps[from] < 0 or not rooms[from].explore(entries[from]).has(rooms[from].behind(pair[1])):
					continue
				var inside := rooms[to].behind(pair[3])
				if not entries[to].has(inside):
					entries[to].append(inside)
					moved = true
				if steps[to] < 0 or steps[to] > steps[from] + 1:
					steps[to] = steps[from] + 1
					moved = true


## The rooms in the order a player sees them who looks everywhere before going down the stairs.
func route() -> PackedInt32Array:
	var result := PackedInt32Array()
	if start < 0:
		return result
	var keys := {}
	var here := start
	while here >= 0:
		result.append(here)
		keys[places[here].key] = true
		# The nearest room that has not been seen, walking only through those that have.
		var open: Array[int] = [here]
		var asked := {here: true}
		var next := -1
		var stairs := -1
		while open and next < 0:
			var at: int = open.pop_front()
			for joint in joints_of(at):
				var other: int = joint["b"] if joint["a"] == at else joint["a"]
				if asked.has(other) or not _is_open(joint["lock"], keys) or steps[other] < 0:
					continue
				asked[other] = true
				if result.has(other):
					open.append(other)
				elif rooms[other].count("stairs"):
					stairs = other
				elif next < 0:
					next = other
		here = next if next >= 0 else stairs
	return result


func joints_of(number: int) -> Array[Dictionary]:
	return joints.filter(func(joint: Dictionary) -> bool: return joint["a"] == number or joint["b"] == number)


## The doors of a room that lead somewhere.
func open_doors(number: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for joint in joints:
		if joint["a"] == number:
			result.append(joint["door_a"])
		elif joint["b"] == number:
			result.append(joint["door_b"])
	return result


func title(number: int) -> String:
	return rooms[number].name if rooms[number] else places[number].room


func count(what: String) -> int:
	var sum := 0
	for room in rooms:
		sum += room.count(what) if room else 0
	return sum


## Rooms on the way to the stairs; -1: there is no way.
func way_to_stairs() -> int:
	var best := -1
	for i in rooms.size():
		if rooms[i] and rooms[i].count("stairs") and steps[i] >= 0 and (best < 0 or steps[i] < best):
			best = steps[i]
	return best


## [{text, place}]: what would go wrong in the game.
func problems() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if places.is_empty():
		return result
	var tell := func(check: String, text: String, place: int) -> void:
		if DungeonLists.is_checked(check):
			result.append({"text": text, "place": place})
	for i in places.size():
		if rooms[i] == null:
			tell.call("missing", "The room \"%s\" does not exist any more." % places[i].room, i)
	for pair in overlaps:
		tell.call("overlap", "\"%s\" and \"%s\" stand on top of each other." % [title(pair.x), title(pair.y)], pair.y)
	var starts := 0
	for room in rooms:
		starts += int(room != null and room.count("start") > 0)
	if starts == 0:
		tell.call("start", "No room has a Start; the player begins in \"%s\"." % title(start) if start >= 0 else "There is no room to start in.", start)
	elif starts > 1:
		tell.call("start", "There are %d rooms with a Start; the player begins in \"%s\"." % [starts, title(start)], start)
	var key_places := {}
	for i in places.size():
		if places[i].key:
			key_places.get_or_add(places[i].key, []).append(i)
	for i in places.size():
		if rooms[i] == null or steps[i] >= 0:
			continue
		if joints_of(i).is_empty():
			tell.call("unreached", "\"%s\" is not joined to any other room." % title(i), i)
			continue
		# Only the rooms right behind the lock are named; those behind them follow.
		for joint in joints_of(i):
			var other: int = joint["b"] if joint["a"] == i else joint["a"]
			if steps[other] < 0:
				continue
			if joint["lock"] == "" or DungeonLists.lock(joint["lock"])["opens"] != "key":
				tell.call("unreached", "\"%s\" cannot be reached: inside \"%s\" something blocks the way to its door." % [title(i), title(other)], i)
				continue
			var color := MadeLists.title(DungeonLists.LOCKS, joint["lock"])
			if key_places.get(joint["lock"], []).has(i):
				tell.call("unreached", "\"%s\" cannot be reached: the %s key lies inside, behind its own lock." % [title(i), color], i)
			elif key_places.has(joint["lock"]):
				tell.call("unreached", "\"%s\" cannot be reached: the %s key lies in \"%s\", and nobody gets there either." % [title(i), color, title(key_places[joint["lock"]][0])], i)
			else:
				tell.call("unreached", "\"%s\" cannot be reached: the %s key is nowhere in the dungeon." % [title(i), color], i)
	if result.is_empty() and steps.has(-1):
		tell.call("unreached", "\"%s\" cannot be reached from the start." % title(steps.find(-1)), steps.find(-1))
	if count("stairs") == 0:
		tell.call("stairs", "There are no Stairs, so the dungeon has no end.", -1)
	for color: String in key_places:
		if not joints.any(func(joint: Dictionary) -> bool: return joint["lock"] == color):
			tell.call("useless", "The %s key opens nothing." % MadeLists.title(DungeonLists.LOCKS, color), key_places[color][0])
	for i in places.size():
		for door in places[i].locks:
			if rooms[i] and places[i].locks[door] and not open_doors(i).has(door):
				tell.call("useless", "\"%s\" has a lock on a door that leads nowhere." % title(i), i)
				break
	# A key that is used up opens only one of them.
	for color: String in key_places:
		var closed := joints.filter(func(joint: Dictionary) -> bool: return joint["lock"] == color).size()
		if DungeonLists.lock(color)["used_up"] and closed > key_places[color].size():
			tell.call("useless", "%d doors need the %s key, but only %d lie in the dungeon, and each is used up." % [closed, MadeLists.title(DungeonLists.LOCKS, color), key_places[color].size()], key_places[color][0])
	if DungeonLists.is_checked("same"):
		var seen := {}
		for i in places.size():
			seen.get_or_add(places[i].room, []).append(i)
		for key: String in seen:
			if seen[key].size() > int(DungeonLists.limit("same")):
				tell.call("same", "\"%s\" stands there %d times." % [title(seen[key][0]), seen[key].size()], seen[key][0])
	return result
