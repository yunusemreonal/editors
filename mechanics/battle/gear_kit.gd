@tool
class_name GearKit
extends RefCounted
## Everything that is worn, put together for a fight: the moves of the weapon, all powers and all protection.

## WeaponMove; empty: the usual swing.
var moves: Array[WeaponMove] = []
var charged: WeaponMove
var charge_time := 0.8
## The next move follows if the player strikes again within this time.
var combo_time := 0.5
var damage_kind := ""
var held: Texture2D
var powers: Array[FightPower] = []
## Kind of damage -> share that is kept off (0.25 = a quarter less).
var resists := {}
## Effects that cannot be given to the player.
var immune := PackedStringArray()


## The same number for the same kit, whichever object it is.
func number() -> int:
	var parts := [charge_time, combo_time, damage_kind, resists, immune, number_of(charged)]
	for one: Resource in moves + powers:
		parts.append(number_of(one))
	return parts.hash()


static func number_of(thing: Resource) -> int:
	if thing == null:
		return 0
	var parts := []
	for property in thing.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["usage"] & PROPERTY_USAGE_STORAGE and not thing.get(property["name"]) is Object:
			parts.append(thing.get(property["name"]))
	return parts.hash()
