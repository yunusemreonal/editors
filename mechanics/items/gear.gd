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

## Used items that still work: [{item, left}]
var active: Array[Dictionary] = []

## Only held: a picture that nobody holds is gone right after it was drawn.
var _items := {}


func _ready() -> void:
	_items = BagItem.all()
	for key in OS.get_environment(TRY).split(",", false):
		var item := BagItem.read(key) as GearItem
		if item:
			give(key, 3 if item.use == GearItem.Use.USED_UP else 1)
			wear(key)


func _process(delta: float) -> void:
	for i in range(active.size() - 1, -1, -1):
		active[i]["left"] -= delta
		if active[i]["left"] <= 0.0:
			var item: GearItem = active[i]["item"]
			active.remove_at(i)
			message.emit("%s wears off" % item.name)
			_after_change()


## A new game begins.
func reset() -> void:
	active.clear()
	changed.emit()


# --- Values -------------------------------------------------------------------


## A value of the game with everything that is worn and everything that still works.
func value(key: String) -> Variant:
	return GearRules.value(key, Game.get(key), items_at_work())


func items_at_work() -> Array[GearItem]:
	var result := worn_items()
	for one in active:
		result.append(one["item"])
	return result


func worn_items() -> Array[GearItem]:
	var result: Array[GearItem] = []
	for key: String in Game.worn:
		var item := BagItem.read(key) as GearItem
		if item:
			result.append(item)
	return result


## The picture of the weapon in the hand; null: the usual sword.
func held() -> Texture2D:
	for item in worn_items():
		if item.held:
			return item.held
	return null


# --- Bag ----------------------------------------------------------------------


func count(key: String) -> int:
	return int(Game.bag.get(key, 0))


## A negative number takes them away.
func give(key: String, how_many := 1) -> void:
	var now := maxi(count(key) + how_many, 0)
	if now:
		Game.bag[key] = now
	else:
		Game.bag.erase(key)
	# Nothing is worn that is not there any more.
	while Game.worn.count(key) > now:
		Game.worn.erase(key)
	_after_change()


# --- Wearing ------------------------------------------------------------------


func is_worn(key: String) -> bool:
	return Game.worn.has(key)


## What is worn at a place of the body: keys.
func worn_at(slot: String) -> PackedStringArray:
	var result := PackedStringArray()
	for key: String in Game.worn:
		var item := BagItem.read(key) as GearItem
		if item and item.slot == slot:
			result.append(key)
	return result


## Can it be worn or used now?
func is_allowed(item: GearItem) -> bool:
	return ValueCheck.all_hold(item.needs, read)


## For conditions: "coins" or "item:flower".
func read(key: String) -> Variant:
	return count(key.trim_prefix(ValueList.ITEM)) if key.begins_with(ValueList.ITEM) else value(key)


func wear(key: String) -> bool:
	var item := BagItem.read(key) as GearItem
	if item == null or item.use != GearItem.Use.WORN or not is_allowed(item) or Game.worn.count(key) >= count(key):
		return false
	var room := int(Game.gear_slots.get(item.slot, 0))
	if room < 1:
		return false
	var there := worn_at(item.slot)
	# The one that has been worn longest makes room.
	if there.size() >= room:
		Game.worn.erase(there[0])
	Game.worn.append(key)
	_after_change()
	Sounds.play("wear")
	return true


func take_off(key: String) -> void:
	if Game.worn.has(key):
		Game.worn.erase(key)
		_after_change()
		Sounds.play("wear")


# --- Using up -----------------------------------------------------------------


func use(key: String) -> bool:
	var item := BagItem.read(key) as GearItem
	if item == null or item.use != GearItem.Use.USED_UP or count(key) < 1 or not is_allowed(item):
		return false
	if item.is_for_a_while():
		# The same one again begins anew instead of counting twice.
		var again := active.find_custom(func(one: Dictionary) -> bool: return one["item"] == item)
		if again >= 0:
			active[again]["left"] = item.seconds
		else:
			active.append({"item": item, "left": item.seconds})
	elif not _change_now(item):
		message.emit("You do not need it now")
		return false
	give(key, -1)
	Sounds.play("potion")
	return true


## Returns false if nothing would be different (a healing potion at full health).
func _change_now(item: GearItem) -> bool:
	var before := {}
	for change in item.changes:
		if change == null:
			continue
		if change.value.begins_with(ValueList.ITEM):
			var other := change.value.trim_prefix(ValueList.ITEM)
			give(other, int(change.applied(count(other))) - count(other))
			before[change.value] = null
		else:
			if not before.has(change.value):
				before[change.value] = Game.get(change.value)
			Game.set(change.value, change.applied(Game.get(change.value)))
	_after_change()
	return before.keys().any(func(key: String) -> bool: return before[key] == null or before[key] != Game.get(key))


func _after_change() -> void:
	Game.health = mini(Game.health, int(value("max_health")))
	changed.emit()
