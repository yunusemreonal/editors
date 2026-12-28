@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Unit Maker" page: a unit from a role and a price, more levels for a unit, and what a unit should cost.
## The numbers come from the units that are already there, so a new one fits among them.

const Source = preload("unit_source.gd")
const Values = preload("res://mechanics/events/event_values.gd")
const USUAL := {"hit_points": 15.0, "attack": 2.2, "defend": 2.4, "speed": 4.0, "price": 60.0, "days": 10.0, "upkeep": 1.0, "workers": 100.0}
## A price is worked out against this many units.
const COMPARED := 8
## What a role does better or worse than an average unit of the same price: [title, note, {...}]
const ROLES := [
	["Front line", "Takes a lot, hits a little less. Stands well when it defends.", {"hit_points": 1.4, "attack": 0.8, "defend": 1.2, "speed": 1.0}],
	["Attacker", "Hits hard when it attacks, weak when it is attacked.", {"hit_points": 0.9, "attack": 1.5, "defend": 0.8, "speed": 1.1}],
	["Shooters", "Hits from afar and keeps its distance.", {"hit_points": 0.7, "attack": 1.1, "defend": 1.1, "speed": 1.0, "range": 0.3, "manner": "skirmish"}],
	["Riders", "Fast, goes around the front.", {"hit_points": 1.0, "attack": 1.2, "defend": 0.8, "speed": 3.0, "manner": "flank"}],
	["Heavy guns", "Reaches very far, slow, helpless up close, hits every second round.", {"hit_points": 0.6, "attack": 2.4, "defend": 2.4, "speed": 0.6, "range": 1.5, "reload": 2, "aims": "best"}],
	["Support", "Hardly fights; the whole army fights better. What that is worth cannot be tried alone: look at it on the page Battles.", {"hit_points": 0.8, "attack": 0.4, "defend": 0.4, "speed": 1.0, "manner": "hold", "abilities": ["drums"], "alone": false}],
	["Elite", "Everything a little better, for the last moment.", {"hit_points": 1.1, "attack": 1.1, "defend": 1.1, "speed": 1.1, "manner": "reserve", "abilities": ["last_stand"]}],
	["Ship", "Moves on water.", {"hit_points": 1.6, "attack": 1.4, "defend": 1.4, "speed": 4.0, "range": 1.0, "moves": "water"}],
]

var open := Callable()
var role := 0
var title := ""
var kind := ""
var armor := ""
var good := ""
var bad := ""
var price := 80.0
var fit := true
## Which unit gets levels or a price.
var chosen := ""
var levels := 2
var stronger := 25.0
var dearer := 30.0
var longer := 20.0
var _box: VBoxContainer
var _answer: Label
var _fair := 0.0


func folder() -> String:
	return UnitDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is UnitDef


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return "templates"


func _build(into: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	into.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(_box)


func refresh() -> void:
	if not is_node_ready():
		return
	clear(_box)
	_fair = 0.0
	var armors := Battle.armors()
	if not armors.has(armor):
		armor = armors.keys()[0] if armors else ""
	label(_box, "A new unit from a role", "title")
	titled(_box, "Role", options(ROLES.map(func(each: Array) -> String: return each[0]), role, func(at: int) -> void:
		role = at
		refresh()))
	label(_box, ROLES[role][1], "dim")
	var naming := LineEdit.new()
	naming.text = title
	naming.placeholder_text = ROLES[role][0]
	naming.text_changed.connect(func(text: String) -> void: title = text)
	titled(_box, "Name", naming)
	titled(_box, "Kind", record_picker(ArmyLists.KINDS, kind, func(key: String) -> void: kind = key, "(no kind)"))
	titled(_box, "Armor class", picker(_classes(""), armor, func(key: String) -> void: armor = key))
	titled(_box, "Good against", picker(_classes("(nothing special)"), good, func(key: String) -> void: good = key)).get_child(0).tooltip_text = "Twice as strong"
	titled(_box, "Bad against", picker(_classes("(nothing special)"), bad, func(key: String) -> void: bad = key)).get_child(0).tooltip_text = "Half as strong"
	_number_row("Costs", "price", 1, 100000, 1, Values.title_of("money"))
	var tick := CheckBox.new()
	tick.text = "try it against the other units and change its numbers until it is worth its price"
	tick.button_pressed = fit
	tick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tick.toggled.connect(func(on: bool) -> void: fit = on)
	titled(_box, "Fair", tick)
	button(_box, "Make it", make).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var units := Battle.units()
	if units.is_empty():
		return
	if not units.has(chosen):
		chosen = units.keys()[0]
	var things: Array[Dictionary] = []
	for key: String in units:
		things.append({"key": key, "title": units[key].title(), "group": "", "icon": units[key].icon})
	_box.add_child(HSeparator.new())
	label(_box, "Higher levels and fair prices", "title")
	titled(_box, "Unit", picker(things, chosen, func(key: String) -> void:
		chosen = key
		refresh()))
	_number_row("New levels", "levels", 1, 20, 1, "")
	_number_row("Each is stronger by", "stronger", -90, 500, 1, "%")
	_number_row("costs more by", "dearer", -90, 500, 1, "%")
	_number_row("and takes longer by", "longer", -90, 500, 1, "%")
	button(_box, "Make the levels", make_levels, "They are added above its highest level").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(HSeparator.new())
	var row := HFlowContainer.new()
	_box.add_child(row)
	button(row, "What should it cost?", ask_price, "Fights the %d units with the most similar prices for the same money" % COMPARED + ", attacking and defending, until both win as often")
	var take := button(row, "Give it this price", take_price)
	take.disabled = true
	take.name = "Take"
	_answer = label(_box, "", "dim")


func _classes(none: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if none:
		result.append({"key": "", "title": none, "group": ""})
	var armors := Battle.armors()
	for key: String in armors:
		result.append({"key": key, "title": armors[key].name, "group": "", "icon": armors[key].icon})
	return result


func _number_row(text: String, key: String, low: float, high: float, step: float, ending: String) -> void:
	var box := number_box(get(key), low, high, step, func(to: float) -> void: set(key, to))
	box.suffix = ending
	titled(_box, text, box)


# --- A new unit ---------------------------------------------------------------


## The average unit of the project, for one that costs "price" money.
static func average(units: Dictionary) -> Dictionary:
	var total := {}
	var count := 0
	var classes := maxi(Battle.armors().size(), 1)
	for def: UnitDef in units.values():
		var money: float = def.costs.get("money", 0.0) / def.comes
		if money <= 0.0 or def.attacking.is_empty() and def.defending.is_empty():
			continue
		count += 1
		var sum := func(side: Dictionary) -> float: return side.values().reduce(func(all: float, one: float) -> float: return all + one, 0.0) / classes / def.reload
		var one := {"hit_points": def.hit_points, "attack": sum.call(def.attacking), "defend": sum.call(def.defending), "price": money,
			"days": float(def.training_days), "upkeep": def.upkeep.get("money", 0.0), "workers": def.costs.get("workers", 0.0) / def.comes}
		for key: String in one:
			total[key] = total.get(key, 0.0) + one[key]
	if count == 0:
		return USUAL.duplicate()
	for key: String in total:
		total[key] /= count
	total["speed"] = USUAL["speed"]
	return total


func make() -> String:
	var units := Battle.units()
	var usual := average(units)
	var how: Dictionary = ROLES[role][2]
	# Twice the price: health and strength each grow by the root of it, together they make it twice as good.
	var more := sqrt(price / usual["price"]) if usual["price"] > 0.0 else 1.0
	var made := UnitDef.new()
	made.name = title.strip_edges() if title.strip_edges() else str(ROLES[role][0])
	made.kind = kind
	made.armor = armor
	made.hit_points = snappedf(maxf(usual["hit_points"] * more * how["hit_points"], 1.0), 0.5)
	made.speed = snappedf(usual["speed"] * how["speed"], 0.5)
	made.attack_range = how.get("range", 0.0)
	made.reload = how.get("reload", 1)
	for pair: Array in [["aims", ArmyLists.AIMS], ["manner", ArmyLists.MANNERS], ["moves", ArmyLists.MOVES]]:
		if MadeLists.has(pair[1], how.get(pair[0], "")):
			made.set(pair[0], how[pair[0]])
	made.abilities.assign(how.get("abilities", []).filter(func(key: String) -> bool: return MadeLists.has(ArmyLists.ABILITIES, key)))
	for key: String in Battle.armors():
		var against := 2.0 if key == good else 0.5 if key == bad else 1.0
		made.attacking[key] = snappedf(maxf(usual["attack"] * more * how["attack"] * against, 0.1), 0.1)
		made.defending[key] = snappedf(maxf(usual["defend"] * more * how["defend"] * against, 0.1), 0.1)
	made.costs["money"] = price
	if usual["workers"] > 0.0:
		made.costs["workers"] = snappedf(usual["workers"], 5.0)
	if usual["upkeep"] > 0.0:
		made.upkeep["money"] = snappedf(maxf(usual["upkeep"] * price / usual["price"], 0.1), 0.1)
	made.training_days = maxi(roundi(usual["days"] * price / usual["price"]), 1)
	if fit and how.get("alone", true):
		fit_to_price(made, units)
	title = ""
	var key := write_new(fresh(made), made.name)
	scan()
	open.call(key)
	return key


## Changes health and strength until it wins as often as it loses against the others for the same money.
static func fit_to_price(made: UnitDef, units: Dictionary) -> void:
	for step in 4:
		var fair := fair_price(made, units)
		if fair <= 0.0:
			return
		var by := clampf(sqrt(made.costs["money"] / made.comes / fair), 0.4, 2.5)
		if absf(by - 1.0) < 0.03:
			return
		made.hit_points = snappedf(maxf(made.hit_points * by, 1.0), 0.5)
		for side: Dictionary in [made.attacking, made.defending]:
			for key: String in side:
				side[key] = snappedf(maxf(side[key] * by, 0.1), 0.1)


# --- What it should cost ------------------------------------------------------


## The money with which it wins as often as it loses against the other units of the same money, both attacking and defending.
## 0 if there is nobody to compare it with.
static func fair_price(def: UnitDef, units: Dictionary) -> float:
	const ME := "?"
	var all := units.duplicate()
	all[ME] = def
	var rules := Source.rules()
	var logs := 0.0
	var mine_costs: float = def.costs.get("money", 0.0) / def.comes
	var count := 0
	var others := units.keys().filter(func(key: String) -> bool:
		var other: UnitDef = units[key]
		return other != def and other.costs.get("money", 0.0) > 0.0 and _can_fight(def, other) and _can_fight(other, def))
	# The most similar prices are enough; with dozens of units it would take long.
	others.sort_custom(func(a: String, b: String) -> bool: return absf(units[a].costs["money"] / units[a].comes - mine_costs) < absf(units[b].costs["money"] / units[b].comes - mine_costs))
	for key: String in others.slice(0, COMPARED):
		var money: float = units[key].costs["money"] / units[key].comes
		for attacks: bool in [true, false]:
			# How many of the others are as good as 20 of these?
			var low := 0.02
			var high := 50.0
			var nobody := 0
			for step in 8:
				var middle := sqrt(low * high)
				var mine := {ME: 20 if middle >= 1.0 else roundi(20 / middle)}
				var theirs := {key: roundi(20 * middle) if middle >= 1.0 else 20}
				var result := Battle.chances(mine if attacks else theirs, theirs if attacks else mine, "", all, rules, 16)
				var ahead: float = (result["attacker"] - result["defender"]) * (1.0 if attacks else -1.0)
				nobody += 1 if result["nobody"] > 0.5 else 0
				if ahead > 0.0:
					low = middle
				else:
					high = middle
			# Two that both wait for the other never fight; that says nothing about the price.
			if nobody > 4:
				continue
			logs += log(sqrt(low * high) * money)
			count += 1
	return exp(logs / count) if count else 0.0


static func _can_fight(one: UnitDef, other: UnitDef) -> bool:
	return one.attacking.has(other.armor) or one.defending.has(other.armor)


func ask_price() -> void:
	var units := Battle.units()
	_fair = fair_price(units[chosen], units)
	var now: float = units[chosen].costs.get("money", 0.0) / units[chosen].comes
	_answer.text = "There is no other unit it could fight." if _fair <= 0.0 else "%s costs %s now; for what it can do about %d would be fair. Range, speed and terrain on the map count for more than one battle can show, so take it as a hint." % [
		units[chosen].title(), Source.short(now), roundi(_fair)]
	(_box.find_child("Take", true, false) as Button).disabled = _fair <= 0.0


func take_price() -> void:
	def = read(chosen)
	def.costs["money"] = float(maxi(roundi(_fair * def.comes), 1))
	save(def)
	_answer.text = "%s costs %d now." % [def.title(), def.costs["money"]]


# --- Levels -------------------------------------------------------------------


## Adds levels above the highest one; returns the key of the last.
func make_levels() -> String:
	var units := Battle.units()
	var base: UnitDef = units[chosen].base()
	var top: UnitDef = units.values().filter(func(other: UnitDef) -> bool: return other.base() == base).back()
	var key := top.id()
	for i in int(levels):
		var next: UnitDef = top.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		next.name = ""
		next.previous = key
		var by := 1.0 + stronger / 100.0
		# Health and strength share it: both a little better make the whole unit as much better as asked.
		next.hit_points = snappedf(maxf(next.hit_points * sqrt(by), 0.5), 0.5)
		for side: Dictionary in [next.attacking, next.defending]:
			for against: String in side:
				side[against] = snappedf(maxf(side[against] * sqrt(by), 0.1), 0.1)
		for value: String in next.costs:
			next.costs[value] = maxf(roundf(next.costs[value] * (1.0 + dearer / 100.0)), 1.0) if value != "workers" else next.costs[value]
		for value: String in next.upkeep:
			next.upkeep[value] = snappedf(next.upkeep[value] * (1.0 + dearer / 100.0), 0.1)
		next.training_days = maxi(roundi(next.training_days * (1.0 + longer / 100.0)), 1)
		key = write_new(next, "%s_%d" % [base.id(), top.level() + 1])
		top = load(path_of(key))
	scan()
	open.call(key)
	return key
