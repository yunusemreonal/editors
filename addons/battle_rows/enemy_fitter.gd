@tool
extends RefCounted
## Finds out how hard an enemy is by letting a player fight it, and changes its numbers until it is as hard as wanted.
## A little at a time: call work() in every frame.

const Trial = preload("res://mechanics/enemies/trial_fight.gd")
const Recipes = preload("enemy_recipes.gd")
## So often the numbers are changed at most.
const ROUNDS := 8
## One hit never does more than this many times what it did at the beginning.
const MOST := 3.0

## Numbers of the player, GearRules.numbers(...)
var numbers := {}
var player := "average"
var foe: EnemyDef
var is_done := true
var is_fitting := false
## How a fight went on average: {fights, lost, time, won}
var result := {}
## {lost, time}: what it should be. 0: whatever.
var wanted := {}
## The best numbers so far.
var _best: EnemyDef
var _best_miss := INF
var _best_result := {}
var _round := 0
var _start: EnemyDef
var _hurried := 1.0
var _need := 20


## Only finds out. fights: 0 for the number in the Definitions.
func measure(def: EnemyDef, with: Dictionary, who: String, fights := 0) -> void:
	foe = def
	numbers = with.duplicate()
	# So much health that nobody falls: what is lost is counted to the end.
	numbers["health"] = 1000
	player = who
	_need = fights if fights else int(Trial.rule("quick"))
	is_done = false
	is_fitting = false
	_begin()


## Works on a copy until it is right; the result is in "foe".
func fit(def: EnemyDef, with: Dictionary, who: String, lost: float, time: float) -> void:
	measure(def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL), with, who)
	_start = foe.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	wanted = {"lost": lost, "time": time}
	is_fitting = true
	_best = null
	_best_miss = INF
	_round = 0
	_hurried = 1.0


func _begin() -> void:
	result = {"fights": 0, "lost": 0.0, "time": 0.0, "won": 0.0}


## 0 - 1
func progress() -> float:
	var part: float = result.get("fights", 0) / maxf(_need, 1.0)
	return clampf((_round + part) / ROUNDS if is_fitting else part, 0.0, 1.0)


## Fights for about this long; true when it is done.
func work(milliseconds: int) -> bool:
	var until := Time.get_ticks_msec() + milliseconds
	while not is_done and Time.get_ticks_msec() < until:
		var one := Trial.play([[foe]] as Array[Array], player, numbers)
		var n: int = result["fights"]
		for key: String in ["lost", "time"]:
			result[key] = (result[key] * n + one[key]) / (n + 1.0)
		result["won"] = (result["won"] * n + float(one["won"])) / (n + 1.0)
		result["fights"] = n + 1
		if result["fights"] >= _need:
			if is_fitting:
				_next()
			else:
				is_done = true
	return is_done


func _next() -> void:
	var miss := 0.0
	if wanted["time"] > 0.0:
		miss += absf(log(maxf(result["time"], 0.5) / wanted["time"]))
	if wanted["lost"] >= 0.0:
		miss += absf(result["lost"] - wanted["lost"]) / maxf(wanted["lost"], 1.0)
	if miss < _best_miss:
		_best_miss = miss
		_best = foe.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		_best_result = result.duplicate()
	_round += 1
	if miss < 0.12 or _round >= ROUNDS:
		foe = _best
		result = _best_result
		is_done = true
		return
	if wanted["time"] > 0.0:
		# The way to it takes time as well, so health changes the time less than one would think.
		foe.health = maxi(roundi(foe.health * clampf(wanted["time"] / maxf(result["time"], 0.5), 0.4, 2.5)), 1)
	if wanted["lost"] >= 0.0:
		_change_damage(clampf(wanted["lost"] / maxf(result["lost"], 0.15), 0.4, 2.5))
	_begin()


## Damage is a whole number, and mostly a small one; what is missing comes from the tempo.
func _change_damage(times: float) -> void:
	var wanted_times := times
	var before := Recipes.strongest(foe)
	var share := times
	if times > 1.0:
		# One that never hits does not get better by hitting harder: that would only kill at once whoever slips.
		var first := Recipes.strongest(_start)
		times = minf(times, maxf(maxf(first * MOST, first + 1.0) / maxf(before, 1.0), 1.0)) if result["lost"] > 0.05 else 1.0
		share = times
	if before >= 1.0:
		var goal := maxf(roundf(before * times), 1.0)
		share = goal / before
		for attack: EnemyAttack in foe.attacks:
			if attack and attack.hurts() and attack.damage > 0:
				attack.damage = maxi(roundi(attack.damage * share), 1)
		if foe.touch_damage > 0:
			foe.touch_damage = maxi(roundi(foe.touch_damage * share), 1)
	var left := clampf(wanted_times / maxf(share, 0.01), 0.6, 1.6)
	var tempo := clampf(_hurried * left, 0.5, 1.8)
	if is_equal_approx(tempo, _hurried):
		return
	_hurried = tempo
	for at in foe.attacks.size():
		var attack: EnemyAttack = foe.attacks[at]
		var first: EnemyAttack = _start.attacks[at]
		if attack:
			for key: String in ["ready_time", "recover_time", "rest_time"]:
				attack.set(key, first.get(key))
			Recipes.hurry(attack, _hurried)


## The player hardly ever gets hurt although it should be.
func is_too_easy() -> bool:
	return is_fitting and is_done and wanted["lost"] > 0.0 and result["lost"] < wanted["lost"] * 0.4


## Only the numbers fit() has changed, put into an enemy that stays the same file.
static func take_over(from: EnemyDef, to: EnemyDef) -> void:
	to.health = from.health
	to.touch_damage = from.touch_damage
	for at in mini(from.attacks.size(), to.attacks.size()):
		if from.attacks[at] and to.attacks[at]:
			for key: String in ["damage", "ready_time", "recover_time", "rest_time"]:
				to.attacks[at].set(key, from.attacks[at].get(key))
