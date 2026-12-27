@tool
extends RefCounted
## How much health a player loses against enemies, found out by letting one fight them many times.
## Used by the Dungeon and the Items screens.
## The enemies stand in an empty room: spikes, arrows, pits and pillars are not counted.

const Trial = preload("res://mechanics/enemies/trial_fight.gd")
const Store = preload("res://addons/ui_kit/scripts/store.gd")
const FIGHTS := 20

## name -> value of game/values.gd
var numbers := {}

## Enemies and player -> health lost on average.
var _known := {}
## [{key, waves, skill, fights, lost}]
var _todo: Array[Dictionary] = []


## The enemies or the values of the player may have changed.
func forget() -> void:
	_known.clear()
	_todo.clear()
	numbers.clear()
	for value: Dictionary in Store.list():
		numbers[value["name"]] = value["value"]


## Health lost in a fight with these; -1: not known yet, ask again later.
## with: other numbers for the player, for example with a better sword.
func lost(waves: Array[Array], skill: Trial.Skill, with := {}) -> float:
	if waves.is_empty():
		return 0.0
	var worn := with.get("kit") as GearKit
	var key := "%d %d %d" % [skill, HeroBrain.NUMBERS.map(func(one: String) -> Variant: return with.get(one)).hash() if with else 0, worn.number() if worn else 0]
	for wave in waves:
		var names := wave.map(func(def: EnemyDef) -> String: return def.id())
		names.sort()
		key += "|" + ",".join(names)
	if _known.has(key):
		return _known[key]
	if not _todo.any(func(one: Dictionary) -> bool: return one["key"] == key):
		_todo.append({"key": key, "waves": waves, "skill": skill, "with": with if with else numbers, "fights": 0, "lost": 0.0})
	return -1.0


## Fights for about this long; true if something new is known.
func work(milliseconds: int) -> bool:
	var until := Time.get_ticks_msec() + milliseconds
	var news := false
	while _todo and Time.get_ticks_msec() < until:
		var one: Dictionary = _todo[0]
		# So much health that nobody falls: what is lost is counted to the end.
		var tough: Dictionary = one["with"].duplicate()
		tough["health"] = 1000
		one["lost"] += Trial.play(one["waves"], one["skill"], tough)["lost"]
		one["fights"] += 1
		if one["fights"] >= FIGHTS:
			_known[one["key"]] = one["lost"] / FIGHTS
			_todo.pop_front()
			news = true
	return news


func is_busy() -> bool:
	return not _todo.is_empty()
