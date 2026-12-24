class_name Army
extends Node
## The army of the country: training units, paying for them, upgrading and dismissing them.
## Unit types come from res://mechanics/army/units/ (Units screen of the editor). Armies do not move on the map yet.

signal changed

const Values = preload("res://mechanics/events/event_values.gd")
const WORKERS := "workers"

@export var time: Node
@export var buildings: Node
@export var research: Research

## Key -> number
var units := {}
## Units being trained: [{key, days}]; the first Game.training_places of them make progress.
var training: Array[Dictionary] = []

var defs := {}


## Read here, before the _ready of the Army window, which lists them.
func _enter_tree() -> void:
	defs = Battle.units()


func _ready() -> void:
	add_to_group("save")
	if time:
		time.day_passed.connect(_on_day_passed)
	_count_upkeep()


func _on_day_passed(_day: int, _month: int, _year: int) -> void:
	for order: Dictionary in training.slice(0, Game.training_places):
		order["days"] -= 1
		if order["days"] <= 0:
			training.erase(order)
			units[order["key"]] = units.get(order["key"], 0) + 1
			Game.notify(defs[order["key"]].title(), "Ready for duty.", "sword")
			Sounds.play("unit_trained")
	_pay()
	_count_upkeep()
	changed.emit()


# --- Values: money, iron, item:lumber... --------------------------------------


func have(value: String) -> float:
	if value.begins_with(Values.ITEM):
		return buildings.total_of(value.trim_prefix(Values.ITEM)) if buildings else 0
	var now: Variant = Game.get_value(value)
	return float(now) if now is int or now is float else 0.0


func _change(value: String, by: float) -> void:
	if value.begins_with(Values.ITEM):
		if buildings:
			buildings.change_total(value.trim_prefix(Values.ITEM), roundi(by))
	elif Game.has_value(value):
		var now: Variant = Game.get_value(value)
		Game.set_value(value, roundi(now + by) if now is int else now + by)


## "Not enough: Lumber" or ""
func _why_not_pay(price: Dictionary) -> String:
	for value: String in price:
		if have(value) < price[value]:
			return "Not enough: %s" % Values.title_of(value)
	return ""


# --- Upkeep -------------------------------------------------------------------


## Value -> what the whole army needs per day
func daily_upkeep() -> Dictionary:
	var total := {}
	for key: String in units:
		for value: String in defs[key].upkeep:
			total[value] = total.get(value, 0.0) + units[key] * defs[key].upkeep[value]
	for value: String in total:
		total[value] = ceili(total[value])
	return total


## If something runs out, one unit that needs it goes home every day.
func _pay() -> void:
	var due := daily_upkeep()
	for value: String in due:
		var there := have(value)
		_change(value, -minf(there, due[value]))
		if there >= due[value]:
			continue
		var dearest := ""
		for key: String in units:
			var needs: float = defs[key].upkeep.get(value, 0.0)
			if needs > 0.0 and (dearest == "" or needs > defs[dearest].upkeep.get(value, 0.0)):
				dearest = key
		if dearest:
			Game.notify("Not enough %s" % Values.title_of(value), "%s went home." % defs[dearest].title(), "alert")
			dismiss(dearest)


func _count_upkeep() -> void:
	Game.army_upkeep = int(daily_upkeep().get("money", 0))


# --- Levels -------------------------------------------------------------------


## Key of the next level; "" if there is none.
func next_level(key: String) -> String:
	for other: String in defs:
		if defs[other].previous == key and other != key:
			return other
	return ""


## The highest level of this unit whose technology is known. Only that one is trained.
func newest(key: String) -> String:
	var result := key
	var at := next_level(key)
	while at and at != key:
		if why_locked(at) == "":
			result = at
		at = next_level(at)
	return result


func why_locked(key: String) -> String:
	return research.why_locked("unit:" + key) if research else ""


# --- Training -----------------------------------------------------------------


## Why this unit cannot be trained; "" if it can.
func why_not_train(key: String) -> String:
	if why_locked(key):
		return why_locked(key)
	if newest(key) != key:
		return "Lvl. %d is trained instead" % defs[newest(key)].level()
	var missing := why_no_buildings(key)
	return missing if missing else _why_not_pay(defs[key].costs)


## Its buildings must stand in a single province.
func why_no_buildings(key: String) -> String:
	var needed: Array[String] = defs[key].buildings
	if needed.is_empty() or buildings == null:
		return ""
	var there := {}
	for b: Dictionary in buildings.buildings + buildings.sites:
		there.get_or_add(b["province"], {})[b["type"]] = true
	for province: int in there:
		if there[province].has_all(needed):
			return ""
	return "Needs in one province: " + ", ".join(needed.map(func(type: String) -> String: return TechLibrary.title_of("building:" + type)))


func train(key: String) -> bool:
	if why_not_train(key):
		Sounds.play("not_allowed")
		return false
	_begin(key, defs[key].costs)
	return true


func _begin(key: String, price: Dictionary) -> void:
	for value: String in price:
		_change(value, -price[value])
	training.append({"key": key, "days": defs[key].training_days})
	changed.emit()


## An upgrade costs what the new level costs more than the old one.
func upgrade_price(key: String) -> Dictionary:
	var result := {}
	var to: UnitDef = defs[newest(key)]
	for value: String in to.costs:
		var more: float = to.costs[value] - defs[key].costs.get(value, 0.0)
		if more > 0.0:
			result[value] = more
	return result


func why_not_upgrade(key: String) -> String:
	if units.get(key, 0) <= 0:
		return "There are none"
	if newest(key) == key:
		return "No newer level is known"
	var missing := why_no_buildings(newest(key))
	return missing if missing else _why_not_pay(upgrade_price(key))


## One of them goes back to training and comes out as the newest level.
func upgrade(key: String) -> bool:
	if why_not_upgrade(key):
		Sounds.play("not_allowed")
		return false
	var price := upgrade_price(key)
	_remove_one(key)
	_begin(newest(key), price)
	_count_upkeep()
	return true


func _remove_one(key: String) -> void:
	units[key] -= 1
	if units[key] <= 0:
		units.erase(key)


## The unit goes home; its men become workers again.
func dismiss(key: String) -> void:
	if units.get(key, 0) <= 0:
		return
	_remove_one(key)
	_change(WORKERS, defs[key].costs.get(WORKERS, 0.0))
	_count_upkeep()
	changed.emit()


# --- Save / load --------------------------------------------------------------


func save_data() -> Dictionary:
	return {"units": units.duplicate(), "training": training.duplicate(true)}


## Deleted unit types are dropped.
func load_data(data: Dictionary) -> void:
	units.clear()
	for key: String in data.get("units", {}):
		if defs.has(key):
			units[key] = int(data["units"][key])
	training.clear()
	for order: Dictionary in data.get("training", []):
		if defs.has(order["key"]):
			training.append({"key": order["key"], "days": int(order["days"])})
	_count_upkeep()
	changed.emit()
