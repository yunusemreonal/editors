class_name Army
extends Node
## The army of the country: training units, paying for them, upgrading and dismissing them.
## Unit types come from res://mechanics/army/units/ (Units screen of the editor), what happens when upkeep is missing, what comes
## back and all words from Units > Definitions. Armies do not move on the map yet; army.fight() fights a battle.

signal changed

const Values = preload("res://mechanics/events/event_values.gd")

@export var time: Node
@export var buildings: Node
@export var research: Research

## Key -> number
var units := {}
## Units being trained: [{key, days}]; the first Game.training_places of them make progress, see in_progress().
var training: Array[Dictionary] = []
## Value -> days in a row its upkeep could not be paid
var missing := {}

var defs := {}

## The node that knows every value; for conditions, and for what changes when a unit is ready.
var _events: GameEvents


## Read here, before the _ready of the Army window, which lists them.
func _enter_tree() -> void:
	defs = Battle.units()


func _ready() -> void:
	add_to_group("save")
	_events = get_parent().get_node_or_null("Events") as GameEvents
	if time:
		time.day_passed.connect(_on_day_passed)
	_count_upkeep()


func _on_day_passed(_day: int, _month: int, _year: int) -> void:
	for order: Dictionary in in_progress():
		order["days"] -= 1
		if order["days"] <= 0:
			training.erase(order)
			units[order["key"]] = units.get(order["key"], 0) + int(order.get("count", 1))
			tell("ready", {"unit": defs[order["key"]].title()})
			if _events:
				_events.apply_all(defs[order["key"]].effects)
	_pay()
	_count_upkeep()
	changed.emit()


## Shows and plays one of Units > Definitions > Messages and sounds.
func tell(key: String, words := {}) -> void:
	if MadeLists.value(ArmyLists.MESSAGES, key, "shown"):
		Game.notify(MadeLists.title(ArmyLists.MESSAGES, key).format(words), (MadeLists.value(ArmyLists.MESSAGES, key, "text") as String).format(words), MadeLists.value(ArmyLists.MESSAGES, key, "icon"))
	var sound: String = MadeLists.value(ArmyLists.MESSAGES, key, "sound")
	if sound:
		Sounds.play(sound)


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
			return ArmyLists.text("not_enough", {"what": Values.title_of(value)})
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


## If something runs out, units go home: Units > Definitions > When upkeep is missing.
func _pay() -> void:
	var due := daily_upkeep()
	for value: String in missing.keys():
		if not due.has(value):
			missing.erase(value)
	for value: String in due:
		var there := have(value)
		_change(value, -minf(there, due[value]))
		if there >= due[value]:
			missing.erase(value)
			continue
		missing[value] = missing.get(value, 0) + 1
		var rule := _rule_for(value)
		if rule == "" or missing[value] <= int(MadeLists.value(ArmyLists.SHORTAGES, rule, "days")):
			continue
		for i in int(MadeLists.value(ArmyLists.SHORTAGES, rule, "units")):
			var going := _who_goes(value, MadeLists.value(ArmyLists.SHORTAGES, rule, "who"))
			if going == "":
				break
			tell("gone", {"what": Values.title_of(value), "unit": defs[going].title()})
			dismiss(going, false)


## The line for this value, or the one for anything; "" if there is none.
func _rule_for(value: String) -> String:
	var result := ""
	for key: String in MadeLists.records(ArmyLists.SHORTAGES):
		var about: String = MadeLists.value(ArmyLists.SHORTAGES, key, "value")
		if about == value:
			return key
		if about == "" and result == "":
			result = key
	return result


## who: "dearest" needs the most of the value, "least" the least of it, "many" is there most often
func _who_goes(value: String, who: String) -> String:
	var found := ""
	var most := -INF
	for key: String in units:
		var needs: float = defs[key].upkeep.get(value, 0.0)
		var rank: float = {"dearest": needs, "least": -needs, "many": float(units[key])}[who]
		if needs > 0.0 and rank > most:
			found = key
			most = rank
	return found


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
		return ArmyLists.text("instead", {"level": defs[newest(key)].level()})
	for why: String in [why_no_buildings(key), why_conditions(key), _why_too_many(key), _why_full()]:
		if why:
			return why
	return _why_not_pay(defs[key].costs)


## "Treasury: at least 100" if a condition of the unit is not true; "" if all are.
func why_conditions(key: String) -> String:
	for condition: EventCondition in defs[key].conditions:
		if condition and not is_true(condition):
			return Values.condition_text(condition)
	return ""


func is_true(condition: EventCondition) -> bool:
	return condition.holds(_events.read(condition.value) if _events else have(condition.value))


## How many there are of a unit or a kind, with those in training.
func _with_training(is_one: Callable) -> int:
	var total := 0
	for key: String in units:
		total += units[key] if is_one.call(key) else 0
	for order in training:
		total += int(order.get("count", 1)) if is_one.call(order["key"]) else 0
	return total


func _why_too_many(key: String) -> String:
	var def: UnitDef = defs[key]
	if def.most > 0 and _with_training(func(other: String) -> bool: return other == key) + def.comes > def.most:
		return ArmyLists.text("most", {"count": def.most})
	var most := int(MadeLists.value(ArmyLists.KINDS, def.kind, "most")) if def.kind else 0
	if most > 0 and _with_training(func(other: String) -> bool: return defs[other].kind == def.kind) + def.comes > most:
		return ArmyLists.text("most", {"count": most})
	return ""


func _why_full() -> String:
	return ArmyLists.text("full") if Game.training_orders > 0 and training.size() >= Game.training_orders else ""


## The orders that have a place; the others wait. A kind of units can have places of its own.
func in_progress() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var used := {}
	for order in training:
		var kind: String = defs[order["key"]].kind
		var own := int(MadeLists.value(ArmyLists.KINDS, kind, "places")) if kind else 0
		var place := kind if own > 0 else ""
		if used.get(place, 0) < (own if own > 0 else Game.training_places):
			used[place] = used.get(place, 0) + 1
			result.append(order)
	return result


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
	return ArmyLists.text("need_buildings", {"buildings": ", ".join(needed.map(func(type: String) -> String: return TechLibrary.title_of("building:" + type)))})


func train(key: String) -> bool:
	if why_not_train(key):
		tell("refused")
		return false
	_begin(key, defs[key].costs, defs[key].comes)
	return true


func _begin(key: String, price: Dictionary, count := 1) -> void:
	for value: String in price:
		_change(value, -price[value])
	training.append({"key": key, "days": defs[key].training_days, "count": count})
	changed.emit()


## An upgrade costs what the new level costs more than the old one (times army_upgrade_share).
func upgrade_price(key: String) -> Dictionary:
	var result := {}
	var to: UnitDef = defs[newest(key)]
	for value: String in to.costs:
		var more: float = (to.costs[value] / to.comes - defs[key].costs.get(value, 0.0) / defs[key].comes) * Game.army_upgrade_share
		if more > 0.0:
			result[value] = more
	return result


func why_not_upgrade(key: String) -> String:
	if units.get(key, 0) <= 0:
		return ArmyLists.text("none_there")
	if newest(key) == key:
		return ArmyLists.text("no_newer")
	for why: String in [why_no_buildings(newest(key)), why_conditions(newest(key)), _why_full()]:
		if why:
			return why
	return _why_not_pay(upgrade_price(key))


## One of them goes back to training and comes out as the newest level.
func upgrade(key: String) -> bool:
	if why_not_upgrade(key):
		tell("refused")
		return false
	var price := upgrade_price(key)
	_remove_one(key)
	_begin(newest(key), price)
	_count_upkeep()
	return true


func count_of(key: String) -> int:
	return units.get(key, 0)


## For events: units that join or leave without costs. Returns how many really did.
func give(key: String, by: int) -> int:
	if not defs.has(key):
		return 0
	var change := maxi(by, -count_of(key))
	units[key] = count_of(key) + change
	if units[key] <= 0:
		units.erase(key)
	_count_upkeep()
	changed.emit()
	return change


func _remove_one(key: String) -> void:
	units[key] -= 1
	if units[key] <= 0:
		units.erase(key)


## The unit goes home; a part of its costs comes back: Units > Definitions > What comes back.
func dismiss(key: String, by_player := true) -> void:
	if units.get(key, 0) <= 0:
		return
	_remove_one(key)
	for back: String in MadeLists.records(ArmyLists.GIVES_BACK):
		var value: String = MadeLists.value(ArmyLists.GIVES_BACK, back, "value")
		if defs[key].costs.has(value) and (by_player or not MadeLists.value(ArmyLists.GIVES_BACK, back, "sent")):
			_change(value, defs[key].costs[value] / defs[key].comes * MadeLists.value(ArmyLists.GIVES_BACK, back, "share") / 100.0)
	_count_upkeep()
	changed.emit()


# --- Battles ------------------------------------------------------------------


## The whole army against another one: army.fight({"militia": 10}, "forest"). Those that fall are gone; how it ended is told.
## attacks: false if the others came to us. circumstances: ["fort"], from Units > Definitions. Returns what Battle.fight gives.
func fight(enemy: Dictionary, terrain := "", attacks := true, circumstances: Array = []) -> Dictionary:
	var me := 0 if attacks else 1
	var ours := units.duplicate()
	var water := false
	if buildings and buildings.map_view and buildings.map_view.map and buildings.map_view.map.terrains.has(terrain):
		water = buildings.map_view.map.is_water_terrain(terrain)
	if terrain:
		for key: String in ours.keys():
			if not defs[key].can_enter(terrain, water):
				ours.erase(key)
	var with := Battle.rules(Game.get_value)
	with["circumstances"] = circumstances
	var random := RandomNumberGenerator.new()
	var result := Battle.fight(ours if attacks else enemy, enemy if attacks else ours, terrain, defs, with, random)
	var lost := 0
	for key: String in ours:
		var gone: int = ours[key] - result["left"][me].get(key, 0)
		lost += gone
		units[key] -= gone
		if units[key] <= 0:
			units.erase(key)
	tell("draw" if result["winner"] < 0 else "won" if result["winner"] == me else "lost", {"lost": lost, "ending": MadeLists.title(ArmyLists.ENDINGS, Battle.ending(result))})
	_count_upkeep()
	changed.emit()
	return result


# --- Save / load --------------------------------------------------------------


func save_data() -> Dictionary:
	return {"units": units.duplicate(), "training": training.duplicate(true), "missing": missing.duplicate()}


## Deleted unit types are dropped.
func load_data(data: Dictionary) -> void:
	units.clear()
	for key: String in data.get("units", {}):
		if defs.has(key):
			units[key] = int(data["units"][key])
	training.clear()
	for order: Dictionary in data.get("training", []):
		if defs.has(order["key"]):
			training.append({"key": order["key"], "days": int(order["days"]), "count": int(order.get("count", 1))})
	missing.clear()
	for value: String in data.get("missing", {}):
		missing[value] = int(data["missing"][value])
	_count_upkeep()
	changed.emit()
