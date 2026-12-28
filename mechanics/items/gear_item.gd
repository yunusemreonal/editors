@tool
class_name GearItem
extends BagItem
## An item of the player: something to wear, to use up, or just to carry.
## Edited in the Items screen of the editor; every setting is also here, in the Inspector.

enum Use { WORN, USED_UP, CARRIED }

## Worn, used or only carried. For things that are not worn their kind decides (empty: the first kind that is used, or only carried).
@export var use := Use.WORN:
	get:
		if use == Use.WORN or not MadeLists.has(ItemLists.KINDS, kind):
			return use
		return Use.CARRIED if MadeLists.value(ItemLists.KINDS, kind, "does") == ItemLists.CARRIED else Use.USED_UP
## Worn: where, from ItemLists.PLACES.
@export var slot := "Weapon"
## From ItemLists.RARITIES.
@export var rarity := "Common"
## Worn: these values are different as long as it is worn. Used up: they change when it is used.
@export var changes: Array[ValueChange] = []
## Used up: the changes last this many seconds. 0: they stay.
@export_range(0.0, 600.0, 0.5, "or_greater") var seconds := 0.0
## What has to be true to wear or use it. Empty: always.
@export var needs: Array[ValueCheck] = []
## FightPower: "when it hits, 25%: Burning".
@export var powers: Array[Resource] = []
## Key of a file in res://sets/.
@export var set_key := ""

@export_group("Weapon")
## How it looks in the hand, standing upright. Empty: the usual sword.
@export var held: Texture2D
## Kind of its damage, from BattleLists.DAMAGE. Empty: Physical.
@export var damage_kind := ""
## WeaponMove: they follow each other while the player keeps striking. Empty: the usual swing.
@export var moves: Array[Resource] = []
## The next move follows if the player strikes again within this time; otherwise it begins with the first.
@export_range(0.0, 3.0, 0.05, "or_greater") var combo_time := 0.5
## Comes after holding the button for charge_time. Empty: holding does nothing.
@export var charged: WeaponMove
@export_range(0.1, 5.0, 0.05, "or_greater") var charge_time := 0.8

@export_group("Protection")
## Kind of damage -> share that is kept off. 0.25: a quarter less, 1: nothing gets through.
@export var resists := {}
## Effects the player cannot get while wearing it.
@export var immune := PackedStringArray()

@export_group("Gets better")
## ItemLevel, one after the other.
@export var levels: Array[Resource] = []
## ItemRoll: properties it may have by chance when it is found.
@export var rolls: Array[Resource] = []
@export_range(0, 6) var rolls_from := 0
@export_range(0, 6) var rolls_to := 1

@export_group("Editor")
## The wishes it was made from in the Items screen (New weapon), so that it can be opened there again. The game does not use it.
@export var recipe := {}

## What the player reads about it: another name for "about".
var text: String:
	get:
		return about
	set(to):
		about = to
## Set for an item that was made from another one: improved, or found with properties of its own.
var made_from := ""
var level := 0


func id() -> String:
	return made_from if made_from else super()


## Key of its kind in ItemLists.KINDS; "" for things that are worn.
func kind_key() -> String:
	if use == Use.WORN or MadeLists.has(ItemLists.KINDS, kind):
		return "" if use == Use.WORN else kind
	return ItemLists.kind_that([ItemLists.CARRIED] if use == Use.CARRIED else [ItemLists.USED_UP, ItemLists.USED])


## What its kind says: of_kind("word")
func of_kind(column: String) -> Variant:
	return MadeLists.value(ItemLists.KINDS, kind_key(), column)


## Is it still there after it was used?
func stays() -> bool:
	return kind_key() != "" and of_kind("does") == ItemLists.USED


## "Weapon", "Potion": where it is worn, or its kind.
func kind_name() -> String:
	return MadeLists.title(ItemLists.PLACES, slot) if use == Use.WORN else MadeLists.title(ItemLists.KINDS, kind_key())


## Does the player strike with it?
func is_weapon() -> bool:
	return use == Use.WORN and (ItemLists.fights(slot) or not moves.is_empty())


## Do the changes only count for a while?
func is_for_a_while() -> bool:
	return use == Use.WORN or (use == Use.USED_UP and seconds > 0.0)


## Does it do more than change numbers? Then it cannot be compared by numbers alone.
func is_special() -> bool:
	return not powers.is_empty() or not moves.is_empty() or charged != null or not resists.is_empty() or not immune.is_empty() or set_key != "" or damage_kind != ""


## The item as it is with this many improvements and with the properties it was found with.
## rolled: [[name, value, action, amount]]
func made(at_level: int, rolled := []) -> GearItem:
	var result: GearItem = duplicate()
	result.made_from = id()
	result.level = clampi(at_level, 0, levels.size())
	result.changes = changes.duplicate()
	for i in result.level:
		if levels[i]:
			result.changes.append_array(levels[i].changes)
	for one: Array in rolled:
		var change := ValueChange.new()
		change.value = one[1]
		change.action = one[2]
		change.amount = one[3]
		result.changes.append(change)
	result.name = name
	if rolled:
		result.name += " " + str(rolled[0][0])
	if result.level:
		result.name += " +%d" % result.level
	return result


## Throws the dice for a new one that is found: [[name, value, action, amount]]
func roll() -> Array:
	var result := []
	var left := rolls.filter(func(one: ItemRoll) -> bool: return one and one.weight > 0.0)
	for i in randi_range(mini(rolls_from, rolls_to), maxi(rolls_from, rolls_to)):
		if left.is_empty():
			break
		var sum := 0.0
		for one: ItemRoll in left:
			sum += one.weight
		var ticket := randf() * sum
		for one: ItemRoll in left:
			ticket -= one.weight
			if ticket <= 0.0:
				var change := one.make(GearRules.is_whole(one.value))
				result.append([one.name, change.value, change.action, change.amount])
				left.erase(one)
				break
	return result


static func everything() -> Dictionary[String, GearItem]:
	var result: Dictionary[String, GearItem] = {}
	var items := BagItem.all()
	for key in items:
		if items[key] is GearItem:
			result[key] = items[key]
	return result
