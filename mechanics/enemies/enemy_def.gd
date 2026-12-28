@tool
class_name EnemyDef
extends MadeThing
## A kind of enemy. The file name is its key: res://enemies/slime.tres -> "slime".
## Edited in the Enemies screen of the editor; every setting is also here, in the Inspector.

const FOLDER := "res://enemies/"

## What it can do until it sees the player; the ways themselves are in EnemyLists.IDLES.
class Before:
	const STANDS := "stands"
	const WANDERS := "wanders"
	const HIDES := "hides"

## How it can come to the player; the ways themselves are in EnemyLists.WALKS.
class Walks:
	const STRAIGHT := "straight"
	const ZIGZAG := "zigzag"
	const CIRCLES := "circles" ## Around the player, until it can attack.
	const AWAY := "away" ## It runs away.

## Files of the first version kept numbers.
const OLD_BEFORE := ["stands", "wanders", "hides"]
const OLD_WALKS := ["straight", "zigzag", "circles", "away"]

@export var name := "New enemy"
@export var picture: Texture2D
## Height of the picture in the game, in pixels.
@export_range(8.0, 400.0, 1.0, "or_greater") var tall := 56.0
## Half of its width: the part that can be hit.
@export_range(4.0, 120.0, 1.0, "or_greater") var body := 16.0
## The picture gets this color; white: as it is. For other versions of the same enemy.
@export var tint := Color.WHITE
## Key of EnemyLists.FAMILIES.
@export var family := ""
## Key of EnemyLists.RANKS: where its health is shown, how much stronger it is.
@export var rank := "normal"
## Its health is shown large at the top of the screen. Files of the first version had only this.
var is_boss: bool:
	get:
		return MadeLists.value(EnemyLists.RANKS, rank, "bar") == "screen"
	set(to):
		rank = "boss" if to else "normal"
## For the maker; the game does not show it.
@export_multiline var note := ""

@export_group("Strength")
@export_range(1, 1000, 1, "or_greater") var health := 6
## Damage when the player runs into it. 0: harmless.
@export_range(0, 100, 1, "or_greater") var touch_damage := 1
## 1: pushed back by the sword as usual, 0: does not move at all.
@export_range(0.0, 2.0, 0.05) var pushed := 1.0
## A hit stops what it is doing for this long. 0: nothing stops it.
@export_range(0.0, 2.0, 0.05) var stunned := 0.25
## Kind of the damage and effect of touching it.
@export var touch_kind := ""
@export var touch_effect := ""

@export_group("Protection")
## Kind of damage -> times. 2: weak against it, 0.5: half, 0: does nothing. Kinds that are not here count once.
@export var takes := {}
## Effects that cannot be given to it.
@export var immune := PackedStringArray()
## A shield in front of it, this many degrees wide. It is down while it hits and rests. 0: none.
@export_range(0.0, 360.0, 5.0) var shield := 0.0
## × damage that goes through the shield.
@export_range(0.0, 1.0, 0.05) var shield_lets := 0.0

@export_group("Movement")
## Key of EnemyLists.IDLES.
@export_storage var before: Variant = "wanders":
	set(to):
		before = OLD_BEFORE[clampi(to, 0, OLD_BEFORE.size() - 1)] if to is int else str(to)
## Hides: it comes out when the player is this close.
@export var hidden_until := 90.0
## Shown while it hides. Empty: it cannot be seen.
@export var hidden_picture: Texture2D
## Key of EnemyLists.WALKS.
@export_storage var walks: Variant = "straight":
	set(to):
		walks = OLD_WALKS[clampi(to, 0, OLD_WALKS.size() - 1)] if to is int else str(to)
## Runs away when this share of its health is left. 0: never.
@export_range(0.0, 1.0, 0.05) var flees_below := 0.0
## When it notices the player, others this close notice, too.
@export var calls := 0.0
## Pixels per second. The player walks with Game.walk_speed.
@export var speed := 90.0
## How far it sees; walls are in the way.
@export var sight := 260.0
## Gives up if the player is out of sight this long, in seconds.
@export var gives_up_after := 3.0
## Goes back when it is this far from its place. 0: follows the player everywhere.
@export var leash := 0.0
## It wants to be this far from the player. 0: comes as close as it can.
@export var keeps_distance := 0.0
## It walks over pits and spikes.
@export var flies := false

@export_group("Attacks")
## EnemyAttack
@export var attacks: Array[Resource] = []
## Seconds between two attacks, whichever they are.
@export var pause := 0.4
## EnemyPhase, the one that begins first comes first.
@export var phases: Array[Resource] = []
## FightPower
@export var powers: Array[Resource] = []

@export_group("Leaves behind")
@export var coins_from := 0
@export var coins_to := 2
@export_range(0.0, 1.0, 0.05) var heart_chance := 0.15
## ItemDrop
@export var drops: Array[Resource] = []
## What changes in the game when it falls: a gate opens, a quest goes on...
@export var changes: Array[ValueChange] = []
## It is only there if all of these are true.
@export var checks: Array[ValueCheck] = []

@export_group("Look and sound")
## Key of EnemyLists.DEATHS.
@export var dies := "squash"
## Pixels it hops while walking.
@export var hop := 3.0
## Flies: this high above the floor.
@export var lift := 10.0
@export var sound_notices: AudioStream
## Instead of the sounds "enemy_hurt" and the one of its way to disappear.
@export var sound_hurt: AudioStream
@export var sound_dies: AudioStream


static func read(key: String) -> EnemyDef:
	return MadeLists.thing_at(FOLDER + key + ".tres") as EnemyDef if key else null


static func all() -> Dictionary[String, EnemyDef]:
	var result: Dictionary[String, EnemyDef] = {}
	var found := MadeLists.things_in(FOLDER)
	for key: String in found:
		if found[key] is EnemyDef:
			result[key] = found[key]
	return result


func takes_of(kind: String) -> float:
	var of := kind if kind else BattleLists.PLAIN
	if takes.has(of):
		return float(takes[of])
	if family:
		if of in MadeLists.value(EnemyLists.FAMILIES, family, "weak"):
			return MadeLists.value(EnemyLists.FAMILIES, family, "weak_times")
		if of in MadeLists.value(EnemyLists.FAMILIES, family, "strong"):
			return MadeLists.value(EnemyLists.FAMILIES, family, "strong_times")
	return 1.0


## A number of its rank: "health", "damage", "coins"...
func of_rank(key: String) -> float:
	return MadeLists.value(EnemyLists.RANKS, rank, key)


## Its health when a fight begins.
func most_health() -> int:
	return maxi(roundi(health * of_rank("health")), 1)


## Height of its picture.
func high() -> float:
	return tall * of_rank("size")


## A setting of what it does until it sees the player.
func idle(key: String) -> Variant:
	return MadeLists.value(EnemyLists.IDLES, before, key)


## All powers, those of the phases too.
func all_powers() -> Array[FightPower]:
	var result: Array[FightPower] = []
	for power: FightPower in powers:
		if power:
			result.append(power)
	for phase: EnemyPhase in phases:
		if phase:
			for power: FightPower in phase.begins:
				if power:
					result.append(power)
	return result


func attack_named(title: String) -> EnemyAttack:
	for attack: EnemyAttack in attacks:
		if attack and attack.name == title:
			return attack
	return null


## What would go wrong in the game, or be unfair. What counts as unfair is in EnemyLists.CHECKS.
func problems() -> PackedStringArray:
	var result := PackedStringArray()
	if picture == null and EnemyLists.warns("picture"):
		result.append("It has no picture.")
	for pair: Array in [["family", EnemyLists.FAMILIES], ["rank", EnemyLists.RANKS], ["before", EnemyLists.IDLES], ["walks", EnemyLists.WALKS], ["dies", EnemyLists.DEATHS]]:
		if get(pair[0]) and not MadeLists.has(pair[1], get(pair[0])):
			result.append("%s: \"%s\" does not exist any more." % [pair[1]["title"], get(pair[0])])
	var harmful := touch_damage > 0
	var farthest := 0.0
	for attack: EnemyAttack in attacks:
		if attack == null:
			continue
		harmful = harmful or attack.damage > 0 and attack.hurts() or attack.does() == EnemyAttack.Kind.SUMMON
		farthest = maxf(farthest, attack.to_distance)
		result.append_array(_problems_of(attack))
	for number in phases.size() + 1:
		if attacks and not attacks.any(func(one: EnemyAttack) -> bool: return one and one.is_in_phase(number)):
			result.append("It has no attack in the phase \"%s\"." % ("Start" if number == 0 else phases[number - 1].name))
	for i in range(1, phases.size()):
		if phases[i].below >= phases[i - 1].below:
			result.append("The phase \"%s\" never comes: \"%s\" begins later or at the same health." % [phases[i - 1].name if phases[i].below > phases[i - 1].below else phases[i].name, phases[i].name])
	for power in all_powers():
		result.append_array(power.problems(true))
	if touch_effect and EffectDef.read(touch_effect) == null:
		result.append("Touching it gives the effect \"%s\", which does not exist." % touch_effect)
	if EnemyLists.warns("untouchable"):
		if shield >= 300.0 and shield_lets <= 0.0 and attacks.is_empty():
			result.append("Nothing gets past its shield, and it never puts it down.")
		if not takes.is_empty() and takes.values().all(func(times: float) -> bool: return times <= 0.0) and takes.has(BattleLists.PLAIN):
			result.append("The usual sword cannot hurt it. The player needs another kind of damage.")
	if MadeLists.value(EnemyLists.WALKS, walks, "does") == "away" and gives_up_after < 1.0:
		result.append("It runs away and forgets the player at once.")
	if not harmful and EnemyLists.warns("harmless"):
		result.append("It cannot hurt the player: it has no attack, and touching it does nothing.")
	if keeps_distance > 0.0 and not attacks.is_empty() and keeps_distance * 0.75 > farthest and EnemyLists.warns("distance"):
		result.append("It stays %d away from the player, but its attacks only start closer than %d." % [roundi(keeps_distance), roundi(farthest)])
	for drop: ItemDrop in drops:
		if drop and BagItem.read(drop.item) == null:
			result.append("It leaves an item behind that does not exist: \"%s\"." % drop.item)
	return result


func _problems_of(attack: EnemyAttack) -> PackedStringArray:
	var result := PackedStringArray()
	if not MadeLists.has(EnemyLists.ATTACKS, attack.kind):
		result.append("The kind of \"%s\" does not exist any more: %s" % [attack.name, attack.kind])
	var does := attack.does()
	if does == EnemyAttack.Kind.SUMMON:
		if EnemyDef.read(attack.enemy) == null:
			result.append("\"%s\" calls no enemy; choose one." % attack.name)
	elif attack.damage == 0 and attack.effect == "" and does != EnemyAttack.Kind.BLINK:
		result.append("\"%s\" does no damage." % attack.name if attack.hurts() else "\"%s\" heals nothing." % attack.name)
	if attack.from_distance >= attack.to_distance:
		result.append("\"%s\" never starts: the player would have to be farther than %d and closer than %d." % [attack.name, roundi(attack.from_distance), roundi(attack.to_distance)])
	elif attack.to_distance > attack.farthest(body) + EnemyLists.limit("short") and attack.walks <= 0.0 and EnemyLists.warns("short"):
		result.append("\"%s\" starts when the player is %d away but only hits up to %d; it often hits nothing." % [attack.name, roundi(attack.to_distance), roundi(attack.farthest(body))])
	if attack.ready_time < EnemyLists.limit("fast") and attack.hurts() and EnemyLists.warns("fast"):
		result.append("\"%s\" comes after %.2f seconds; hardly anybody can react that fast." % [attack.name, attack.ready_time])
	if attack.effect and EffectDef.read(attack.effect) == null:
		result.append("\"%s\" gives the effect \"%s\", which does not exist." % [attack.name, attack.effect])
	if attack.then and attack_named(attack.then) == null:
		result.append("After \"%s\" comes \"%s\", which does not exist." % [attack.name, attack.then])
	if does == EnemyAttack.Kind.GROUND and attack.mark_time + attack.ready_time < EnemyLists.limit("floor") and EnemyLists.warns("floor"):
		result.append("The places of \"%s\" hurt after %.2f s; nobody gets away that fast." % [attack.name, attack.mark_time + attack.ready_time])
	if not attack.phases.is_empty() and not range(phases.size() + 1).any(func(phase: int) -> bool: return attack.phases.has(phase)):
		result.append("\"%s\" never comes: it belongs to no phase." % attack.name)
	if attack.weight <= 0.0 and not attacks.any(func(other: EnemyAttack) -> bool: return other and other.then == attack.name):
		result.append("\"%s\" is never picked, because its weight is 0." % attack.name)
	return result
