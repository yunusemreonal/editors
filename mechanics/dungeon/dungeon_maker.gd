@tool
class_name DungeonMaker
## Puts a random dungeon together from the rooms of its pool, step by step (DungeonStep). The same number makes the same dungeon.

## How often it starts over if the rooms do not fit.
const TRIES := 30
## How much a room whose level fits badly is held back, if hard ones come later.
const LEVEL_WEIGHT := 1.6


## Empty: with these rooms it is not possible.
static func make(def: DungeonDef, number: int, shelf: RoomShelf = null) -> Array[DungeonPlace]:
	if shelf == null:
		shelf = RoomShelf.new()
	var by_kind := {}
	for key in def.pool:
		var room := shelf.turned(key, 0, false)
		if room and def.pool[key] > 0.0 and not room.doors.is_empty():
			by_kind.get_or_add(room.kind, {})[key] = def.pool[key]
	var none: Array[DungeonPlace] = []
	var steps := def.recipe()
	if steps.is_empty() or not by_kind.has(steps[0].kind):
		return none
	for again in TRIES:
		var dice := RandomNumberGenerator.new()
		dice.seed = hash([number, again])
		var made := _once(def, steps, by_kind, dice, shelf)
		if made:
			return made
	return none


static func _once(def: DungeonDef, steps: Array[DungeonStep], by_kind: Dictionary, dice: RandomNumberGenerator, shelf: RoomShelf) -> Array[DungeonPlace]:
	var none: Array[DungeonPlace] = []
	var places: Array[DungeonPlace] = []
	var taken: Dictionary[Vector2i, bool] = {}
	# Free doors: {place, door (in the dungeon), way, depth}
	var free: Array[Dictionary] = []
	# Step -> numbers of its places.
	var made_by := {}
	var most := 0
	for step in steps:
		most += maxi(step.to, step.from)
	for at in steps.size():
		var step := steps[at]
		var mine: Array[int] = []
		made_by[step] = mine
		var rooms: Dictionary = by_kind.get(step.kind, {})
		if rooms.is_empty():
			if step.needed:
				return none
			continue
		for i in dice.randi_range(step.from, maxi(step.to, step.from)):
			if places.is_empty():
				var first := DungeonPlace.new()
				first.room = _pick(rooms, dice)
				_put(places, taken, free, first, 0, shelf)
			else:
				var able := free
				if step.where == "last":
					able = free.filter(func(door: Dictionary) -> bool: return door["place"] == places.size() - 1)
				elif step.where == "step" and at > 0:
					var before: Array[int] = made_by[steps[at - 1]]
					var own: Array[int] = mine
					able = free.filter(func(door: Dictionary) -> bool: return before.has(door["place"]) or own.has(door["place"]))
				else:
					able = free.filter(func(door: Dictionary) -> bool: return not door["shut"])
				if not _attach(places, taken, free, able, _allowed(def, rooms, places), dice, step.where, def, most, shelf):
					return none
			var number := places.size() - 1
			mine.append(number)
			if step.ends:
				# Nothing goes on behind it, unless a later step asks for exactly that.
				for door in free:
					if door["place"] == number:
						door["shut"] = true
	for step in steps:
		if step.lock and made_by[step] and not _lock(places, made_by[step], step, dice, shelf):
			return none
	var plan := DungeonPlan.new(places, shelf)
	# Two doors can meet by chance; the last room must not end up next to the first one.
	for step in steps:
		for number: int in made_by[step] if step.away > 0 else []:
			if plan.steps[number] < mini(step.away, places.size() / 2):
				return none
	return places if not plan.steps.has(-1) and plan.overlaps.is_empty() else none


## Without the rooms that have been there often enough.
static func _allowed(def: DungeonDef, rooms: Dictionary, places: Array[DungeonPlace]) -> Dictionary:
	if def.same_room_most <= 0:
		return rooms
	var result := {}
	for key: String in rooms:
		if places.reduce(func(sum: int, place: DungeonPlace) -> int: return sum + int(place.room == key), 0) < def.same_room_most:
			result[key] = rooms[key]
	return result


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
		free.append({"place": places.size() - 1, "door": place.at + door, "way": ways[door], "depth": depth, "shut": false})


## Adds one of these rooms to one of the able doors. where: "far" is as far from the start as possible, "near" the opposite.
static func _attach(places: Array[DungeonPlace], taken: Dictionary[Vector2i, bool], free: Array[Dictionary], able: Array[Dictionary], from: Dictionary, dice: RandomNumberGenerator, where: String, def: DungeonDef, most: int, shelf: RoomShelf) -> bool:
	var doors := able.duplicate()
	_shuffle(doors, dice)
	if where == "far":
		doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] > b["depth"])
	elif where == "near":
		doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] < b["depth"])
	for door: Dictionary in doors:
		var left := from.duplicate()
		if def.harder_later:
			# Level 1 at the start, 5 at the end; a room without a level fits everywhere.
			var wanted := lerpf(1.0, DungeonRoom.LEVELS, clampf(float(places.size()) / maxf(most - 1, 1.0), 0.0, 1.0))
			for key: String in left:
				var level := shelf.turned(key, 0, false).level
				if level > 0:
					left[key] *= exp(-absf(level - wanted) * LEVEL_WEIGHT)
		while left:
			var key := _pick(left, dice)
			left.erase(key)
			var place := fitting(taken, key, door["door"], door["way"], def.rooms_turn, shelf, dice)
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


## Locks every door that leads into these rooms and puts the key somewhere else. What lies behind them needs no second key.
static func _lock(places: Array[DungeonPlace], numbers: Array[int], step: DungeonStep, dice: RandomNumberGenerator, shelf: RoomShelf) -> bool:
	var plan := DungeonPlan.new(places, shelf)
	var before := _without(plan, numbers)
	for number in numbers:
		for joint in plan.joints_of(number):
			if joint["lock"] == "" and before.has(joint["b"] if joint["a"] == number else joint["a"]):
				places[number].locks[joint["door_a"] if joint["a"] == number else joint["door_b"]] = step.lock
	var rules := DungeonLists.lock(step.lock)
	if rules["opens"] != "key":
		return true
	# A key that is used up opens one room only.
	for again in numbers.size() if rules["used_up"] else 1:
		plan = DungeonPlan.new(places, shelf)
		var able: Array[int] = []
		var best := 0
		for i in places.size():
			if not numbers.has(i) and plan.steps[i] > 0 and places[i].key == "":
				# A room of the wanted kind first, then the ones far from the start.
				var worth := plan.steps[i] + (100 if step.key_in and plan.rooms[i].kind == step.key_in else 0)
				if worth > best:
					best = worth
					able.clear()
				if worth == best:
					able.append(i)
		if able.is_empty():
			return false
		places[able[dice.randi_range(0, able.size() - 1)]].key = step.lock
	return true


## The rooms one gets to from the start without going through these.
static func _without(plan: DungeonPlan, numbers: Array[int]) -> Dictionary:
	var result := {}
	var open: Array[int] = [0]
	while open:
		var at: int = open.pop_back()
		if result.has(at) or numbers.has(at):
			continue
		result[at] = true
		for joint in plan.joints_of(at):
			open.append(joint["b"] if joint["a"] == at else joint["a"])
	return result
