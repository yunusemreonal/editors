class_name Army
extends Node
## The army of the country: training units, paying for them, dismissing them.
## Unit types come from res://mechanics/army/units/ (Units screen of the editor). Armies do not move on the map yet.

signal changed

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
			Game.notify(defs[order["key"]].name, "Ready for duty.", "sword")
			Sounds.play("unit_trained")
	_pay()
	_count_upkeep()
	changed.emit()


## Upkeep; if the treasury is empty one unit goes home every day.
func _pay() -> void:
	var due := Game.army_upkeep
	if due <= 0:
		return
	if Game.money >= due:
		Game.money -= due
		return
	Game.money = 0
	var dearest := ""
	for key: String in units:
		if dearest == "" or defs[key].upkeep > defs[dearest].upkeep:
			dearest = key
	if dearest:
		Game.notify("Unpaid soldiers", "%s went home." % defs[dearest].name, "alert")
		dismiss(dearest)


func _count_upkeep() -> void:
	var total := 0.0
	for key: String in units:
		total += units[key] * defs[key].upkeep
	Game.army_upkeep = ceili(total)


## Why this unit cannot be trained; "" if it can.
func why_not_train(key: String) -> String:
	var def: UnitDef = defs[key]
	var locked := research.why_locked("unit:" + key) if research else ""
	if locked:
		return locked
	if Game.money < def.cost:
		return "Not enough: %s" % Game.title_of("money")
	if Game.workers < def.men:
		return "Not enough: %s" % Game.title_of("workers")
	for item: ItemDef in def.items:
		if item and buildings.total_of(item.id()) < def.items[item]:
			return "Not enough: %s" % item.name
	return ""


func train(key: String) -> bool:
	if why_not_train(key):
		Sounds.play("not_allowed")
		return false
	var def: UnitDef = defs[key]
	Game.money -= def.cost
	Game.workers -= def.men
	for item: ItemDef in def.items:
		if item:
			buildings.change_total(item.id(), -def.items[item])
	training.append({"key": key, "days": def.training_days})
	changed.emit()
	return true


## The unit goes home; its men become workers again.
func dismiss(key: String) -> void:
	if units.get(key, 0) <= 0:
		return
	units[key] -= 1
	if units[key] <= 0:
		units.erase(key)
	Game.workers += defs[key].men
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
