@tool
class_name ItemSet
extends MadeThing
## Items that belong together: the more of them are worn, the more they give.
## The file name is its key: res://sets/iron.tres -> "iron". Which items belong to it is written in the items.

const FOLDER := "res://sets/"

@export var name := "New set"
@export var color := Color("#e8c05c")
## SetStep
@export var steps: Array[Resource] = []


static func read(key: String) -> ItemSet:
	return MadeLists.thing_at(FOLDER + key + ".tres") as ItemSet if key else null


static func all() -> Dictionary[String, ItemSet]:
	var result: Dictionary[String, ItemSet] = {}
	var found := MadeLists.things_in(FOLDER)
	for key: String in found:
		if found[key] is ItemSet:
			result[key] = found[key]
	return result


## The items that belong to it: keys.
func pieces() -> PackedStringArray:
	var result := PackedStringArray()
	var items := GearItem.everything()
	for key in items:
		if items[key].set_key == id():
			result.append(key)
	return result
