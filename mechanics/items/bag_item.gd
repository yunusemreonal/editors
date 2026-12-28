@tool
class_name BagItem
extends MadeThing
## Something the player can carry. The file name is the key: res://items/flower.tres -> "flower".
## How many there are is in Game.bag ({"flower": 2}); conditions and changes call it "item:flower".

const FOLDER := "res://items/"

@export var name := "New item"
@export_multiline var about := ""
@export var icon: Texture2D
## Key of ItemLists.KINDS.
@export var kind := ""
@export_range(0, 100000, 1, "or_greater") var price := 10
## Off: it is not offered when the player chooses a gift.
@export var can_give := true


static func read(key: String) -> BagItem:
	return MadeLists.thing_at(FOLDER + key + ".tres") as BagItem if key else null


static func all() -> Dictionary[String, BagItem]:
	var result: Dictionary[String, BagItem] = {}
	var found := MadeLists.things_in(FOLDER)
	for key: String in found:
		if found[key] is BagItem:
			result[key] = found[key]
	return result
