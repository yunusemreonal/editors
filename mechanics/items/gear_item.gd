@tool
class_name GearItem
extends BagItem
## An item of the player: something to wear, to use up, or just to carry.
## Edited in the Items screen of the editor; every setting is also here, in the Inspector.

enum Use { WORN, USED_UP, CARRIED }

const USE_NAMES := ["Worn", "Used up", "Just carried"]

@export var use := Use.WORN
## Where it is worn; the places are in Game.gear_slots.
@export var slot := "Weapon"
## Its color comes from Game.rarities.
@export var rarity := "Common"
@export_multiline var text := ""
## Worn: these values are different as long as it is worn. Used up: they change when it is used.
@export var changes: Array[ValueChange] = []
## Used up: the changes last this many seconds. 0: they stay.
@export_range(0.0, 600.0, 0.5, "or_greater") var seconds := 0.0
## What has to be true to wear or use it. Empty: always.
@export var needs: Array[ValueCheck] = []
## Weapon: how it looks in the hand, standing upright. Empty: the usual sword.
@export var held: Texture2D


## Do the changes only count for a while?
func is_for_a_while() -> bool:
	return use == Use.WORN or (use == Use.USED_UP and seconds > 0.0)


static func everything() -> Dictionary[String, GearItem]:
	var result: Dictionary[String, GearItem] = {}
	var items := BagItem.all()
	for key in items:
		if items[key] is GearItem:
			result[key] = items[key]
	return result
