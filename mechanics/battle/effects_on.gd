@tool
class_name EffectsOn
extends RefCounted
## The effects that are on somebody right now.

## [{def, left, count, wait}]
var active: Array[Dictionary] = []


func has(def: EffectDef) -> bool:
	return active.any(func(one: Dictionary) -> bool: return one["def"] == def)


## Returns the effect that is there afterwards; it can be another one than the one given.
func give(def: EffectDef) -> EffectDef:
	if def == null:
		return null
	var at := active.find_custom(func(one: Dictionary) -> bool: return one["def"] == def)
	if at < 0:
		active.append({"def": def, "left": def.seconds, "count": 1, "wait": def.every})
		at = active.size() - 1
	else:
		active[at]["left"] = def.seconds
		active[at]["count"] = mini(active[at]["count"] + 1, def.most)
	if def.becomes and active[at]["count"] >= def.most and def.becomes != def.id():
		var next := EffectDef.read(def.becomes)
		if next:
			active.remove_at(at)
			# Not in circles.
			if not has(next):
				active.append({"def": next, "left": next.seconds, "count": 1, "wait": next.every})
			return next
	return def


## Those whose damage comes now, once for each time: [def]
func step(delta: float) -> Array[EffectDef]:
	var due: Array[EffectDef] = []
	if active.is_empty():
		return due
	for i in range(active.size() - 1, -1, -1):
		var one := active[i]
		one["left"] -= delta
		one["wait"] -= delta
		if one["wait"] <= 0.001:
			one["wait"] += maxf(one["def"].every, 0.1)
			if one["def"].damage or one["def"].spreads > 0.0:
				for again in one["count"]:
					due.append(one["def"])
		if one["left"] <= 0.0:
			active.remove_at(i)
	return due


func clear() -> void:
	active.clear()


func is_stopped() -> bool:
	return not active.is_empty() and active.any(func(one: Dictionary) -> bool: return one["def"].stops)


func walk() -> float:
	return _product("walk")


func takes() -> float:
	return _product("takes")


func does() -> float:
	return _product("does")


func tempo() -> float:
	return _product("tempo")


func _product(key: String) -> float:
	if active.is_empty():
		return 1.0
	var result := 1.0
	for one in active:
		var times: float = one["def"].get(key)
		if times != 1.0:
			result *= pow(times, one["count"])
	return result
