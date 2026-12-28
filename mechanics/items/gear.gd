extends Node
## What the player wears and uses. Reachable from any code as "Gear":
##     Gear.give("iron_sword")            → into the bag
##     Gear.wear("iron_sword")            → worn; what was there before goes off
##     Gear.use("small_potion")           → used up
##     Gear.value("walk_speed")           → like Game.walk_speed, but with everything that is worn
## The items are files in res://items/. What is in the bag is Game.bag, what is worn is Game.worn; both are saved.

signal changed
## Somebody wants the player to know this.
signal message(text: String)

## Start the game with these items: "iron_sword,leather_boots"
const TRY := "TRY_ITEMS"

## "iron_sword#2": an iron sword with properties of its own; they are in Game.rolled.
const MARK := "#"

## Used items that still work: [{item, left}]
var active: Array[Dictionary] = []
## Kinds of items that cannot be used again yet: kind -> seconds left.
var resting := {}

## Only held: a picture that nobody holds is gone right after it was drawn.
var _items := {}
## Improved items and those with properties of their own, so that they are not made again and again.
var _made := {}
## What is at work now, and for which state of the bag that is true.
var _at_work: Array[GearItem] = []
var _at_work_for := 0
var _kit: GearKit


func _ready() -> void:
	_items = BagItem.all()
	for key in OS.get_environment(TRY).split(",", false):
		var one := BagItem.read(key) as GearItem
		if one:
			wear(give(key, 3 if one.use == GearItem.Use.USED_UP else 1))


func _process(delta: float) -> void:
	for kind: String in resting.keys():
		resting[kind] -= delta
		if resting[kind] <= 0.0:
			resting.erase(kind)
	for i in range(active.size() - 1, -1, -1):
		active[i]["left"] -= delta
		if active[i]["left"] <= 0.0:
			var gone: GearItem = active[i]["item"]
			active.remove_at(i)
			message.emit(_said("ends", gone.name))
			_after_change()


## A new game begins.
func reset() -> void:
	active.clear()
	resting.clear()
	changed.emit()


## A message of the bag; not every text has a place for the name.
static func _said(key: String, with: Variant) -> String:
	var text := ItemLists.word(key)
	return text % with if text.count("%") == 1 else text


# --- Values -------------------------------------------------------------------


## A value of the game with everything that is worn and everything that still works.
func value(key: String) -> Variant:
	if key == "kit":
		return kit()
	return GearRules.value(key, Game.get(key), items_at_work())


## The moves of the weapon, all powers and all protection.
func kit() -> GearKit:
	items_at_work()
	return _kit


## What is worn, what still works, and what the sets give.
func items_at_work() -> Array[GearItem]:
	var now := [Game.worn, Game.gear_levels, active.map(func(one: Dictionary) -> int: return one["item"].get_instance_id())].hash()
	if _kit == null or now != _at_work_for:
		_at_work_for = now
		_at_work = items_with(Game.worn)
		_kit = GearRules.kit(_at_work)
	return _at_work


## The same if these keys were worn.
func items_with(worn: Array) -> Array[GearItem]:
	var all: Array = worn.map(item).filter(func(one: GearItem) -> bool: return one != null)
	for one in active:
		all.append(one["item"])
	var result: Array[GearItem] = []
	result.assign(GearRules.with_sets(all))
	return result


## An item as the player has it: improved, and with its own properties.
func item(key: String) -> GearItem:
	var base := BagItem.read(base_of(key)) as GearItem
	var level := int(Game.gear_levels.get(key, 0))
	var rolled: Array = Game.rolled.get(key, [])
	if base == null or (level == 0 and rolled.is_empty()):
		return base
	var name_of := "%s %d %d" % [key, level, rolled.hash()]
	if not _made.has(name_of):
		_made[name_of] = base.made(level, rolled)
	return _made[name_of]


## "iron_sword#2" -> "iron_sword"
static func base_of(key: String) -> String:
	return key.get_slice(MARK, 0)


## Everything that lies in the bag, also things that are no GearItem.
func thing(key: String) -> BagItem:
	var gear := item(key)
	return gear if gear else BagItem.read(key)


# --- Bag ----------------------------------------------------------------------


func count(key: String) -> int:
	return int(Game.bag.get(key, 0))


## All of a kind, those with properties of their own, too.
func count_all(base: String) -> int:
	var sum := 0
	for key: String in Game.bag:
		if base_of(key) == base:
			sum += count(key)
	return sum


## A negative number takes them away. Returns the key of the (last) new one: "iron_sword" or "iron_sword#2".
func give(key: String, how_many := 1) -> String:
	var base := BagItem.read(key) as GearItem
	var last := key
	if how_many > 0 and base and base.rolls and base.rolls_to > 0:
		for i in how_many:
			var rolled := base.roll()
			last = key
			if rolled:
				var number := 1
				while Game.rolled.has(key + MARK + str(number)):
					number += 1
				last = key + MARK + str(number)
				Game.rolled[last] = rolled
			Game.bag[last] = count(last) + 1
		_after_change()
		return last
	var left := -how_many
	if how_many < 0 and count(key) < left and not key.contains(MARK):
		# Those with properties of their own go, too, but only after the plain ones.
		left -= count(key)
		for other: String in Game.bag.keys():
			if left > 0 and other != key and base_of(other) == key:
				_set_count(other, 0)
				left -= 1
	_set_count(key, count(key) + how_many)
	_after_change()
	return last


func _set_count(key: String, now: int) -> void:
	if now > 0:
		Game.bag[key] = now
	else:
		Game.bag.erase(key)
		Game.rolled.erase(key)
		Game.gear_levels.erase(key)
	# Nothing is worn that is not there any more.
	while Game.worn.count(key) > maxi(now, 0):
		Game.worn.erase(key)


# --- Improving ----------------------------------------------------------------


## What the next improvement would be; null: there is none.
func next_level(key: String) -> ItemLevel:
	var base := BagItem.read(base_of(key)) as GearItem
	var now := int(Game.gear_levels.get(key, 0))
	return base.levels[now] if base and now < base.levels.size() else null


func can_improve(key: String) -> bool:
	var next := next_level(key)
	return next != null and count(key) > 0 and Game.coins >= next.price and (next.item == "" or count_all(next.item) >= next.count)


## Pays for it and makes it better.
func improve(key: String) -> bool:
	if not can_improve(key):
		return false
	var next := next_level(key)
	Game.coins -= next.price
	if next.item:
		give(next.item, -next.count)
	Game.gear_levels[key] = int(Game.gear_levels.get(key, 0)) + 1
	_after_change()
	message.emit(item(key).name)
	Sounds.play("wear")
	return true


# --- Wearing ------------------------------------------------------------------


func is_worn(key: String) -> bool:
	return Game.worn.has(key)


## What is worn at a place of the body: keys.
func worn_at(slot: String) -> PackedStringArray:
	var result := PackedStringArray()
	for key: String in Game.worn:
		var one := item(key)
		if one and one.slot == slot:
			result.append(key)
	return result


## Can it be worn or used now?
func is_allowed(which: GearItem) -> bool:
	return ValueCheck.all_hold(which.needs, read)


## For conditions: "coins" or "item:flower"; what the conversations know ("now:season", "level:mira") if they are in the game.
func read(key: String) -> Variant:
	if key.contains(":") and not key.begins_with(ValueList.ITEM):
		var talk := get_node_or_null("/root/Talk")
		return talk.read(key) if talk else null
	return count_all(key.trim_prefix(ValueList.ITEM)) if key.begins_with(ValueList.ITEM) else value(key)


func wear(key: String) -> bool:
	var one := item(key)
	if one == null or one.use != GearItem.Use.WORN or not is_allowed(one) or Game.worn.count(key) >= count(key):
		return false
	if room_at(one.slot) < 1:
		return false
	for gone in makes_room(one):
		Game.worn.erase(gone)
	Game.worn.append(key)
	_after_change()
	_play_of(one.slot)
	return true


## What goes off when this one is put on: the one of the same place that has been worn longest, and everything at places
## it shuts. Keys.
func makes_room(one: GearItem) -> PackedStringArray:
	var result := PackedStringArray()
	var there := worn_at(one.slot)
	if there and there.size() >= room_at(one.slot):
		result.append(there[0])
	for place: String in ItemLists.shut_by(one.slot):
		if place != one.slot:
			result.append_array(worn_at(place))
	return result


## How many things can be worn at a place.
func room_at(place: String) -> int:
	return int(ItemLists.places(Game.more_places).get(place, 0))


static func _play_of(place: String) -> void:
	var sound: String = MadeLists.value(ItemLists.PLACES, place, "sound") if MadeLists.has(ItemLists.PLACES, place) else ""
	if sound:
		Sounds.play(sound)


func take_off(key: String) -> void:
	if Game.worn.has(key):
		Game.worn.erase(key)
		_after_change()
		_play_of(item(key).slot if item(key) else "")


# --- Using up -----------------------------------------------------------------


## Things an item does when it is used up: "when it is used: a blast". The dungeon has the fight for that.
signal powers_used(powers: Array)


func use(key: String) -> bool:
	var one := item(key)
	if one == null or one.use != GearItem.Use.USED_UP or count(key) < 1 or not is_allowed(one):
		return false
	var kind := one.kind_key()
	if resting.has(kind):
		message.emit(_said("wait", ceili(resting[kind])))
		return false
	var now: Array = one.powers.filter(func(power: FightPower) -> bool: return power and power.on() == FightPower.When.USED)
	if one.is_for_a_while():
		# The same one again begins anew instead of counting twice.
		var again := active.find_custom(func(other: Dictionary) -> bool: return other["item"].id() == one.id())
		if again >= 0:
			active[again]["left"] = one.seconds
		else:
			active.append({"item": one, "left": one.seconds})
	elif not _change_now(one) and now.is_empty():
		message.emit(ItemLists.word("useless"))
		return false
	if now:
		powers_used.emit(now)
	if kind and one.of_kind("rest") > 0.0:
		resting[kind] = one.of_kind("rest")
	if not one.stays():
		give(key, -1)
	if kind and one.of_kind("sound"):
		Sounds.play(one.of_kind("sound"))
	return true


## Returns false if nothing would be different (a healing potion at full health).
func _change_now(which: GearItem) -> bool:
	var before := {}
	for change in which.changes:
		if change == null:
			continue
		if change.value.begins_with(ValueList.ITEM):
			var other := change.value.trim_prefix(ValueList.ITEM)
			give(other, int(change.applied(count(other), read)) - count(other))
			before[change.value] = null
		else:
			if not before.has(change.value):
				before[change.value] = Game.get(change.value)
			Game.set(change.value, change.applied(Game.get(change.value), read))
	_after_change()
	return before.keys().any(func(key: String) -> bool: return before[key] == null or before[key] != Game.get(key))


func _after_change() -> void:
	Game.health = mini(Game.health, int(value("max_health")))
	changed.emit()
