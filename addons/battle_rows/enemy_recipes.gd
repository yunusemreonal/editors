@tool
extends RefCounted
## Makes whole enemies: from a role (EnemyLists.ROLES), and other versions of one that is there (EnemyLists.VARIANTS).
## Nothing here is written to a file.

## Used while the game has no enemies to compare with.
const PLAIN := {"health": 5.0, "damage": 1.0, "speed": 70.0, "coins": 2.0}
## Half width and height of an enemy of the usual size.
const BODY := 15.0
const TALL := 48.0


## What enemies of this game are usually like: the middle one of each number, without bosses.
static func usual(all: Dictionary) -> Dictionary:
	var result := PLAIN.duplicate()
	var foes := all.values().filter(func(foe: EnemyDef) -> bool: return MadeLists.value(EnemyLists.RANKS, foe.rank, "bar") != "screen")
	if foes.size() < 3:
		return result
	for key: String in result:
		var numbers := foes.map(func(foe: EnemyDef) -> float: return number_of(foe, key)).filter(func(one: float) -> bool: return one > 0.0)
		numbers.sort()
		if numbers:
			result[key] = numbers[numbers.size() / 2]
	return result


static func number_of(foe: EnemyDef, key: String) -> float:
	match key:
		"health":
			return foe.most_health()
		"damage":
			return strongest(foe)
		"coins":
			return (foe.coins_from + foe.coins_to) / 2.0 * foe.of_rank("coins")
	return foe.speed * foe.of_rank("speed")


## The most damage it does with one hit.
static func strongest(foe: EnemyDef) -> float:
	var most := float(foe.touch_damage)
	for attack: EnemyAttack in foe.attacks:
		if attack and attack.hurts():
			most = maxf(most, attack.damage)
	var times := 1.0
	for phase: EnemyPhase in foe.phases:
		if phase:
			times = maxf(times, phase.damage)
	return most * times * foe.of_rank("damage")


## like: the result of usual(). helper: key of the enemy it calls or falls apart into.
static func make(role: String, title: String, like: Dictionary, helper := "", kind := "") -> EnemyDef:
	var of := func(key: String) -> Variant: return MadeLists.value(EnemyLists.ROLES, role, key)
	var made := EnemyDef.new()
	made.name = title
	made.rank = of.call("rank")
	# What the rank multiplies in the game is taken off here, so that the numbers of the role stay true.
	made.health = maxi(roundi(like["health"] * of.call("health") / made.of_rank("health")), 1)
	made.speed = snappedf(like["speed"] * of.call("speed") / made.of_rank("speed"), 1.0)
	made.tall = roundf(TALL * of.call("size") / made.of_rank("size"))
	made.body = roundf(BODY * of.call("size"))
	made.touch_damage = int(of.call("touch"))
	made.pushed = of.call("pushed")
	made.stunned = of.call("stunned")
	made.before = of.call("before")
	made.walks = of.call("walks")
	made.keeps_distance = of.call("keeps")
	made.flies = of.call("flies")
	made.shield = of.call("shield")
	made.sight = maxf(made.sight, made.keeps_distance + 140.0)
	var coins: float = like["coins"] * of.call("coins") / made.of_rank("coins")
	made.coins_from = floori(coins * 0.6)
	made.coins_to = maxi(ceili(coins * 1.4), made.coins_from)
	var damage: float = like["damage"] * of.call("damage") / made.of_rank("damage")
	for key: String in of.call("attacks"):
		add_attack(made, key, damage, helper, kind)
	if of.call("chain") and made.attacks.size() > 1:
		made.attacks[0].then = made.attacks[1].name
	for key: String in of.call("powers"):
		add_power(made, key, helper, kind)
	add_phases(made, of.call("phases"))
	return made


static func add_attack(to: EnemyDef, key: String, damage := 1.0, helper := "", kind := "") -> EnemyAttack:
	var made := EnemyLists.begin(EnemyAttack.new(), EnemyLists.ATTACK_STARTS, key) as EnemyAttack
	if made.hurts():
		made.damage = maxi(roundi(made.damage * damage), 1)
		made.damage_kind = kind
	if made.does() == EnemyAttack.Kind.SUMMON and made.enemy == "":
		made.enemy = helper
	# A large one reaches farther from its middle.
	var more := to.body - BODY
	if made.does() in [EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE, EnemyAttack.Kind.JUMP]:
		made.reach = maxf(roundf(made.reach + more), 15.0)
		made.to_distance = maxf(roundf(made.to_distance + more), 15.0)
	made.name = free_name(to, made.name)
	to.attacks.append(made)
	return made


static func add_power(to: EnemyDef, key: String, helper := "", kind := "") -> FightPower:
	var made := EnemyLists.begin(FightPower.new(), BattleLists.POWER_STARTS, key) as FightPower
	if made.action() in [FightPower.Does.SUMMON, FightPower.Does.TURN] and made.enemy == "":
		made.enemy = helper
	if made.kind == "":
		made.kind = kind
	to.powers.append(made)
	return made


## Phases that say nothing else begin at even steps: one at half, two at two thirds and one third.
static func add_phases(to: EnemyDef, keys: Array) -> void:
	for at in keys.size():
		var made := EnemyLists.begin(EnemyPhase.new(), EnemyLists.PHASE_STARTS, keys[at]) as EnemyPhase
		if not MadeLists.record(EnemyLists.PHASE_STARTS, keys[at]).get("values", {}).has("below"):
			made.below = snappedf(1.0 - (at + 1.0) / (keys.size() + 1.0), 0.05)
		if to.phases and made.below >= to.phases.back().below:
			made.below = maxf(snappedf(to.phases.back().below / 2.0, 0.05), 0.05)
		to.phases.append(made)


## Attacks are found by their names, so no two can have the same.
static func free_name(to: EnemyDef, wanted: String) -> String:
	var name := wanted
	var number := 2
	while to.attack_named(name):
		name = "%s %d" % [wanted, number]
		number += 1
	return name


## Another version of an enemy.
static func variant(from: EnemyDef, key: String, helper := "") -> EnemyDef:
	var of := func(column: String) -> Variant: return MadeLists.value(EnemyLists.VARIANTS, key, column)
	var made := from.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as EnemyDef
	var called: String = of.call("called")
	made.name = called.replace("%s", from.name) if "%s" in called else "%s %s" % [called, from.name]
	made.health = maxi(roundi(from.health * of.call("health")), 1)
	made.speed = snappedf(from.speed * of.call("speed"), 1.0)
	made.tall = roundf(from.tall * of.call("size"))
	made.body = roundf(from.body * of.call("size"))
	made.coins_from = roundi(from.coins_from * of.call("coins"))
	made.coins_to = maxi(roundi(from.coins_to * of.call("coins")), made.coins_from)
	made.tint = from.tint * of.call("tint")
	if of.call("rank"):
		made.rank = of.call("rank")
	var kind: String = of.call("kind")
	var effect: String = of.call("effect")
	if effect and EffectDef.read(effect) == null:
		effect = ""
	var more := made.body - from.body
	for attack: EnemyAttack in made.attacks:
		if attack == null:
			continue
		if attack.hurts() and attack.damage > 0:
			attack.damage = maxi(roundi(attack.damage * of.call("damage")), 1)
			attack.damage_kind = kind if kind else attack.damage_kind
			if attack.effect == "":
				attack.effect = effect
		if attack.does() in [EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE, EnemyAttack.Kind.JUMP]:
			attack.reach = maxf(roundf(attack.reach + more), 15.0)
			attack.to_distance = maxf(roundf(attack.to_distance + more), 15.0)
		hurry(attack, of.call("tempo"))
	if made.touch_damage > 0:
		made.touch_damage = maxi(roundi(made.touch_damage * of.call("damage")), 1)
		made.touch_kind = kind if kind else made.touch_kind
		if made.touch_effect == "":
			made.touch_effect = effect
	for power: FightPower in made.powers:
		if power and power.kind == "":
			power.kind = kind
	var takes := made.takes.duplicate()
	for each: String in of.call("weak"):
		takes[each] = 1.5
	for each: String in of.call("strong"):
		takes[each] = 0.25
	made.takes = takes
	for each: String in of.call("attacks"):
		var damage := maxf(strongest(from) / from.of_rank("damage"), 1.0) * float(of.call("damage"))
		add_attack(made, each, damage, helper, kind)
	for each: String in of.call("powers"):
		add_power(made, each, helper, kind)
	add_phases(made, of.call("phases"))
	return made


## All times of an attack are shorter. times: 2 is twice as fast.
static func hurry(attack: EnemyAttack, times: float) -> void:
	if is_equal_approx(times, 1.0) or times <= 0.0:
		return
	attack.ready_time = maxf(snappedf(attack.ready_time / times, 0.01), minf(attack.ready_time, EnemyLists.limit("fast")))
	attack.recover_time = snappedf(attack.recover_time / times, 0.01)
	attack.rest_time = snappedf(attack.rest_time / times, 0.01)


## The enemy with the least health: a good helper.
static func smallest(all: Dictionary, but := "") -> String:
	var result := ""
	for key: String in all:
		if key != but and (result == "" or all[key].most_health() < all[result].most_health()):
			result = key
	return result
