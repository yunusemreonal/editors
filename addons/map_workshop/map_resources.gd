@tool
extends RefCounted
## Spreads resources over the map in deposits that suit the terrain.

const MapData = preload("map_data.gd")


## Makes a few deposits: rich in the center, poor around it. The terrains field of the resource says on which terrain
## and how often it is found, richness is the amount of a rich deposit. If terrains is empty it can be anywhere.
## Only writes to provinces without this resource. Returns the number of provinces it was put in.
static func place_deposits(map: MapData, key: String, rng: RandomNumberGenerator) -> int:
	var weights: Dictionary = map.resources[key].get("terrains", {})
	var richness: float = map.resources[key].get("richness", 60)
	var candidates: Array[int] = []
	var land := 0
	for id: int in map.provinces:
		if map.is_water(id):
			continue
		land += 1
		if map.resource_amount(id, key) == 0.0 and _weight(map, id, weights) > 0.0:
			candidates.append(id)
	var placed := 0
	for deposit in maxi(1, roundi(land / 45.0)):
		var center := _pick(map, candidates, weights, rng)
		if center == 0:
			break
		# A few very rich deposits, many ordinary ones.
		var size := richness * lerpf(0.3, 1.6, pow(rng.randf(), 2.0))
		map.set_resource_amount(center, key, maxf(1.0, roundf(size)))
		candidates.erase(center)
		placed += 1
		for other: int in map.neighbors_of(center):
			if other in candidates and rng.randf() < 0.45:
				map.set_resource_amount(other, key, maxf(1.0, roundf(size * rng.randf_range(0.15, 0.5))))
				candidates.erase(other)
				placed += 1
	return placed


static func _weight(map: MapData, id: int, weights: Dictionary) -> float:
	return 1.0 if weights.is_empty() else float(weights.get(map.provinces[id]["terrain"], 0.0))


static func _pick(map: MapData, candidates: Array[int], weights: Dictionary, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for id in candidates:
		total += _weight(map, id, weights)
	var roll := rng.randf() * total
	for id in candidates:
		roll -= _weight(map, id, weights)
		if roll <= 0.0:
			return id
	return 0
