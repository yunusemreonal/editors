@tool
class_name DungeonMaker
## Puts a random dungeon together from the rooms of its pool. The same number makes the same dungeon.
## The first room, then ordinary rooms door to door, then treasure rooms, then the last room.

## How often it starts over if the rooms do not fit.
const TRIES := 30
const Kind = DungeonRoom.Kind


## Empty: with these rooms it is not possible.
static func make(def: DungeonDef, number: int, shelf: RoomShelf = null) -> Array[DungeonPlace]:
	if shelf == null:
		shelf = RoomShelf.new()
	var by_kind := {Kind.NORMAL: {}, Kind.START: {}, Kind.TREASURE: {}, Kind.GOAL: {}}
	for key in def.pool:
		var room := shelf.turned(key, 0, false)
		if room and def.pool[key] > 0.0 and not room.doors.is_empty():
			by_kind[room.kind][key] = def.pool[key]
	var none: Array[DungeonPlace] = []
	if by_kind[Kind.START].is_empty():
		return none
	for again in TRIES:
		var dice := RandomNumberGenerator.new()
		dice.seed = hash([number, again])
		var made := _once(def, by_kind, dice, shelf)
		if made:
			return made
	return none


static func _once(def: DungeonDef, by_kind: Dictionary, dice: RandomNumberGenerator, shelf: RoomShelf) -> Array[DungeonPlace]:
	var none: Array[DungeonPlace] = []
	var places: Array[DungeonPlace] = []
	var taken: Dictionary[Vector2i, bool] = {}
	# Free doors: {place, door (in the dungeon), way, depth}
	var free: Array[Dictionary] = []
	var first := DungeonPlace.new()
	first.room = _pick(by_kind[Kind.START], dice)
	_put(places, taken, free, first, 0, shelf)
	for i in dice.randi_range(def.rooms_from, maxi(def.rooms_to, def.rooms_from)):
		if by_kind[Kind.NORMAL].is_empty() or not _attach(places, taken, free, by_kind[Kind.NORMAL], dice, false, def.rooms_turn, shelf):
			return none
	var goal := -1
	if by_kind[Kind.GOAL]:
		if not _attach(places, taken, free, by_kind[Kind.GOAL], dice, true, def.rooms_turn, shelf):
			return none
		goal = places.size() - 1
		# Nothing goes on behind the last room.
		free = free.filter(func(door: Dictionary) -> bool: return door["place"] != goal)
	var treasures: Array[int] = []
	for i in def.treasure_rooms if by_kind[Kind.TREASURE] else 0:
		if not _attach(places, taken, free, by_kind[Kind.TREASURE], dice, false, def.rooms_turn, shelf):
			return none
		treasures.append(places.size() - 1)
		free = free.filter(func(door: Dictionary) -> bool: return door["place"] != places.size() - 1)
	if goal >= 0 and def.last_room_locked and not _lock(places, goal, dice, shelf):
		return none
	if def.treasure_hidden:
		var before := DungeonPlan.new(places, shelf)
		for number in treasures:
			for joint in before.joints_of(number):
				if joint["lock"] == 0:
					places[number].locks[joint["door_a"] if joint["a"] == number else joint["door_b"]] = DungeonPlace.HIDDEN
	var plan := DungeonPlan.new(places, shelf)
	# Two doors can meet by chance; the last room must not end up next to the first one.
	if goal >= 0 and plan.steps[goal] < mini(3, places.size() / 2):
		return none
	return places if not plan.steps.has(-1) and plan.overlaps.is_empty() else none


static func _pick(from: Dictionary, dice: RandomNumberGenerator) -> String:
	var keys := from.keys()
	return keys[dice.rand_weighted(PackedFloat32Array(from.values()))]


static func _put(places: Array[DungeonPlace], taken: Dictionary[Vector2i, bool], free: Array[Dictionary], place: DungeonPlace, depth: int, shelf: RoomShelf) -> void:
	places.append(place)
	var room := shelf.of(place)
	for cell in shelf.cells(room):
		taken[place.at + cell] = true
	var ways := shelf.ways(room)
	for door: Vector2i in ways:
		free.append({"place": places.size() - 1, "door": place.at + door, "way": ways[door], "depth": depth})


## Adds one of these rooms to a free door. far: to a door as far from the start as possible.
static func _attach(places: Array[DungeonPlace], taken: Dictionary[Vector2i, bool], free: Array[Dictionary], from: Dictionary, dice: RandomNumberGenerator, far: bool, may_turn: bool, shelf: RoomShelf) -> bool:
	var doors := free.duplicate()
	_shuffle(doors, dice)
	if far:
		doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] > b["depth"])
	for door: Dictionary in doors:
		var left := from.duplicate()
		while left:
			var key := _pick(left, dice)
			left.erase(key)
			var place := fitting(taken, key, door["door"], door["way"], may_turn, shelf, dice)
			if place:
				free.erase(door)
				_put(places, taken, free, place, door["depth"] + 1, shelf)
				# The two doors that meet are used up.
				var met: Vector2i = door["door"] + door["way"]
				var used := free.find_custom(func(one: Dictionary) -> bool: return one["door"] == met)
				if used >= 0:
					free.remove_at(used)
				return true
	return false


static func _shuffle(list: Array, dice: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := dice.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[other]
		list[other] = kept


## The room so that one of its doors meets this one; null if it does not fit there, however it is turned.
## Without dice the first way that fits is taken, unturned if possible.
static func fitting(taken: Dictionary[Vector2i, bool], key: String, door: Vector2i, way: Vector2i, may_turn: bool, shelf: RoomShelf, dice: RandomNumberGenerator = null) -> DungeonPlace:
	var looks := [[0, false]]
	if may_turn:
		looks = [[0, false], [1, false], [2, false], [3, false], [0, true], [1, true], [2, true], [3, true]]
		if dice:
			_shuffle(looks, dice)
	for look: Array in looks:
		var room := shelf.turned(key, look[0], look[1])
		var ways := shelf.ways(room)
		var able: Array[Vector2i] = []
		for own: Vector2i in ways:
			var at := door + way - own
			if ways[own] == -way and shelf.cells(room).all(func(cell: Vector2i) -> bool: return not taken.has(at + cell)):
				able.append(at)
		if able:
			var place := DungeonPlace.new()
			place.room = key
			place.turns = look[0]
			place.flipped = look[1]
			place.at = able[dice.randi_range(0, able.size() - 1) if dice else 0]
			return place
	return null


## Locks every door of the last room and puts the key somewhere else.
static func _lock(places: Array[DungeonPlace], goal: int, dice: RandomNumberGenerator, shelf: RoomShelf) -> bool:
	var plan := DungeonPlan.new(places, shelf)
	for joint in plan.joints_of(goal):
		var door: Vector2i = joint["door_a"] if joint["a"] == goal else joint["door_b"]
		places[goal].locks[door] = 1
	plan = DungeonPlan.new(places, shelf)
	var able: Array[int] = []
	var best := 0
	for i in places.size():
		if i != goal and plan.steps[i] > 0:
			# A treasure room first, then the ones far from the start.
			var worth := plan.steps[i] + (100 if plan.rooms[i].kind == Kind.TREASURE else 0)
			if worth > best:
				best = worth
				able.clear()
			if worth == best:
				able.append(i)
	if able.is_empty():
		return false
	places[able[dice.randi_range(0, able.size() - 1)]].key = 1
	return true
