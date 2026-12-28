@tool
class_name Fight
extends RefCounted
## Everything that happens between the player and the enemies: who hits whom, shots, effects, powers.
## The dungeon in the game and the trials in the editor use this same one. Walking is not done here: first
## everybody takes a step (HeroBrain.step, EnemyBrain.step) and is moved, then step() is called.

## Somebody comes who was not there; whoever owns the fight puts them in it with join().
signal summoned(def: EnemyDef, at: Vector2)
signal hero_hurt(damage: int)
signal foe_hurt(foe: EnemyBrain, damage: int)
## Name of a sound in res://sounds/.
signal heard(sound: String)
## Something exploded here.
signal blasted(at: Vector2, radius: float)
## Something the player should read.
signal told(text: String)
## A sound of a power or an enemy, at this place.
signal plays(sound: AudioStream, at: Vector2)
## A power changes a value of the game.
signal changes(change: ValueChange)

## Numbers of game/values.gd that a fight asks for, and what they are if the game does not have them.
const RULES := {"touch_push": 30.0, "floor_hurts_every": 0.5, "power_chain": 3, "attack_chain": 8, "sight_when_chasing": 1.4}

var hero: HeroBrain
var foes: Array[EnemyBrain] = []
var shots: Array[FightShot] = []
## Places on the floor that are about to hurt: {at, radius, left, whole, stays, ...}
var marks: Array[Dictionary] = []
## Only to be seen: numbers, blasts, lightning. {kind, at, left, whole, color...}
var sights: Array[Dictionary] = []
## false: nobody watches, so nothing is kept in "sights".
var shows := true
## (at) -> bool: walls stop shots.
var is_blocked := Callable()
## Name -> value now, of those in RULES.
var numbers := {}
## The player can be healed up to this, or to max_health if that is more.
var most_health := 0

## What the player was hurt by, and what hurt the enemies: name -> damage.
var damage_by := {}
var damage_of := {}
## Attack of an enemy -> how often it came, how often it hit the player.
var used := {}
var landed := {}

var _has_shot := false
var _has_begun := false
## One thing sets off another; not without end.
var _depth := 0


func set_hero(brain: HeroBrain) -> void:
	if hero == brain:
		return
	hero = brain
	hero.blocked.connect(_on_blocked)
	hero.dodged.connect(_on_dodged)


## One of RULES.
func rule(key: String) -> float:
	return float(numbers.get(key, RULES[key]))


## No lambdas here: they would hold on to this fight, and it would never be freed.
func join(foe: EnemyBrain) -> void:
	foes.append(foe)
	foe.is_blocked = is_blocked
	foe.sight_when_chasing = rule("sight_when_chasing")
	foe.longest_chain = int(rule("attack_chain"))
	foe.attack_begins.connect(_on_attack)
	foe.hits.connect(_on_hit)
	foe.touched.connect(_on_touched)
	foe.shoots.connect(_on_shoots)
	foe.casts.connect(_on_casts)
	foe.phase_begins.connect(_on_phase)
	foe.notices.connect(_on_notices)
	foe.gives_up.connect(_on_gives_up)
	foe.appears.connect(_on_appears)
	foe.is_useful = _is_useful


func leave(foe: EnemyBrain) -> void:
	foes.erase(foe)


## Nobody and nothing is left; the player goes on.
func clear() -> void:
	foes.clear()
	shots.clear()
	marks.clear()
	sights.clear()


func step(delta: float) -> void:
	if hero == null:
		return
	for foe in foes:
		foe.player_facing = hero.facing
	_step_effects(delta)
	_strike()
	_step_shots(delta)
	_step_marks(delta)
	_step_powers(delta)
	for i in range(sights.size() - 1, -1, -1):
		sights[i]["left"] -= delta
		if sights[i]["left"] <= 0.0:
			sights.remove_at(i)


func living() -> Array[EnemyBrain]:
	var result: Array[EnemyBrain] = []
	for foe in foes:
		if foe.state != EnemyBrain.State.DEAD:
			result.append(foe)
	return result


func is_anybody_left() -> bool:
	for foe in foes:
		if foe.state != EnemyBrain.State.DEAD:
			return true
	return false


# --- The player strikes -------------------------------------------------------


func _strike() -> void:
	if hero.state != HeroBrain.State.SWING:
		_has_shot = false
		_has_begun = false
		return
	if not _has_begun:
		_has_begun = true
		run(hero.kit.powers, FightPower.When.STARTS, hero, hero.at, _nearest(hero.at))
	var move := hero.move
	if move.kind == WeaponMove.Kind.SHOT:
		if not _has_shot:
			_has_shot = true
			for way in FightShot.ways(hero.facing, move.shots, move.spread):
				var shot := FightShot.from_move(move)
				shot.by = hero
				shot.damage = hero.strike(move)
				shot.critical = hero.was_critical
				shot.kind = kind_of(move)
				shot.push = hero.numbers["sword_push"] * move.push
				shoot(shot, hero.at + way * hero.body, way)
		return
	for foe: EnemyBrain in foes.duplicate():
		if foe.is_untouchable() or hero.struck.has(foe) or not hero.sword_touches(foe.at, foe.def.body):
			continue
		hero.struck.append(foe)
		var damage := hero.strike(move)
		var critical := hero.was_critical
		var way := hero.at.direction_to(foe.at)
		if hurt_foe(foe, damage, kind_of(move), way * hero.numbers["sword_push"] * move.push, move.name, critical):
			give(foe, move.effect, move.effect_chance)
			_after_hit(foe, critical)


func kind_of(move: WeaponMove) -> String:
	return move.damage_kind if move.damage_kind else hero.kit.damage_kind


func _after_hit(foe: EnemyBrain, critical: bool) -> void:
	run(hero.kit.powers, FightPower.When.HITS, hero, foe.at, foe)
	if critical:
		run(hero.kit.powers, FightPower.When.CRITICAL, hero, foe.at, foe)


# --- Hurting ------------------------------------------------------------------


## direct: a hit, not something like poison; shields help against it, and it interrupts.
## Returns the damage that was done.
func hurt_foe(foe: EnemyBrain, damage: float, kind := "", push := Vector2.ZERO, what := "", critical := false, direct := true) -> int:
	if foe.is_untouchable() or damage <= 0.0:
		return 0
	var times := foe.def.takes_of(kind)
	if direct and foe.is_shielded(push) and MadeLists.value(BattleLists.DAMAGE, kind if kind else BattleLists.PLAIN, "shield"):
		times *= foe.def.shield_lets
		run(foe.def.powers, FightPower.When.SHIELDED, foe, foe.at, hero)
		run(hero.kit.powers, FightPower.When.SHIELDED, hero, foe.at, foe)
		if times <= 0.0:
			sign_at("blocked", foe.at)
			return 0
	if times <= 0.0:
		sign_at("immune", foe.at)
		return 0
	var done := maxi(roundi(damage * times * foe.effects.takes() * foe.of_phase("takes")), 1)
	done = mini(done, foe.health)
	foe.hurt(done, push, direct)
	damage_of[what] = damage_of.get(what, 0) + done
	sign_at("damage", foe.at - Vector2(0, foe.def.high() * 0.6), done, kind_color(kind), critical or times > 1.0)
	foe_hurt.emit(foe, done)
	if direct:
		_give_of_kind(foe, kind)
		run(foe.def.powers, FightPower.When.HURT, foe, foe.at, hero)
	if foe.state == EnemyBrain.State.DEAD:
		run(foe.def.powers, FightPower.When.DIES, foe, foe.at, hero)
		run(hero.kit.powers, FightPower.When.KILLS, hero, foe.at, foe)
		foe.dies.emit(foe)
		for other: EnemyBrain in living():
			if other != foe and other.state != EnemyBrain.State.CALM:
				run(other.def.powers, FightPower.When.FRIEND_DIES, other, other.at, hero)
	return done


## Some kinds of damage always leave something behind.
func _give_of_kind(who: RefCounted, kind: String) -> void:
	var effect: String = MadeLists.value(BattleLists.DAMAGE, kind if kind else BattleLists.PLAIN, "effect")
	if effect:
		give(who, effect, MadeLists.value(BattleLists.DAMAGE, kind if kind else BattleLists.PLAIN, "chance") / 100.0)


## Returns true if it hurt.
func hurt_hero(damage: float, kind := "", push := Vector2.ZERO, what := "", by: EnemyBrain = null) -> bool:
	if hero.is_safe() or damage <= 0.0:
		return false
	var whole := damage * (1.0 - clampf(hero.kit.resists.get(kind if kind else BattleLists.PLAIN, 0.0), 0.0, 1.0)) * hero.effects.takes()
	if whole <= 0.01:
		sign_at("immune", hero.at)
		return false
	var before := hero.health
	if not hero.hurt(maxi(roundi(whole), 1), push, MadeLists.value(BattleLists.DAMAGE, kind if kind else BattleLists.PLAIN, "armor")):
		return false
	_count_hurt(what, before - hero.health, kind)
	_give_of_kind(hero, kind)
	run(hero.kit.powers, FightPower.When.HURT, hero, hero.at, by)
	return true


func _count_hurt(what: String, damage: int, kind: String) -> void:
	damage_by[what] = damage_by.get(what, 0) + damage
	sign_at("lost", hero.at - Vector2(0, 36), damage, kind_color(kind))
	hero_hurt.emit(damage)


func heal(who: RefCounted, amount: int) -> void:
	var more := 0
	if who == hero:
		more = hero.heal(amount, maxi(most_health, int(hero.numbers["max_health"])))
	else:
		var foe := who as EnemyBrain
		if foe and foe.state != EnemyBrain.State.DEAD:
			more = clampi(foe.def.most_health() - foe.health, 0, amount)
			foe.health += more
	if more > 0:
		sign_at("healed", who.at - Vector2(0, 40), more)


# --- Effects ------------------------------------------------------------------


## who: HeroBrain or EnemyBrain.
func give(who: RefCounted, key: String, chance := 1.0) -> void:
	if key == "" or who == null or who.health <= 0 or (chance < 1.0 and randf() > chance):
		return
	var def := EffectDef.read(key)
	if def == null:
		return
	if (who == hero and hero.kit.immune.has(key)) or (who != hero and who.def.immune.has(key)):
		sign_at("immune", who.at - Vector2(0, 40))
		return
	var is_new: bool = not who.effects.has(def)
	var now: EffectDef = who.effects.give(def)
	if is_new or now != def:
		sign_at("effect", who.at - Vector2(0, 48), now.name, now.color)


func _step_effects(delta: float) -> void:
	if hero.health > 0:
		for def in hero.effects.step(delta):
			if def.damage < 0:
				heal(hero, -def.damage)
			elif def.damage > 0 and hero.health > 0:
				var part := 1.0 - clampf(hero.kit.resists.get(def.kind, 0.0), 0.0, 1.0)
				var lost := roundi(def.damage * part)
				if lost > 0:
					var before := hero.health
					hero.lose(lost)
					_count_hurt(def.name, before - hero.health, def.kind)
	# By number: poison may kill one that calls others, those are added at the end.
	for i in foes.size():
		var foe := foes[i] if i < foes.size() else null
		if foe == null or foe.state == EnemyBrain.State.DEAD or foe.effects.active.is_empty():
			continue
		for def in foe.effects.step(delta):
			if def.spreads > 0.0:
				for other in foes:
					if other != foe and other.health > 0 and other.at.distance_to(foe.at) < def.spreads + foe.def.body + other.def.body and not other.effects.has(def):
						give(other, def.id())
			if def.damage > 0:
				hurt_foe(foe, def.damage, def.kind, Vector2.ZERO, def.name, false, false)
			elif def.damage < 0:
				heal(foe, -def.damage)


# --- Shots --------------------------------------------------------------------


func shoot(shot: FightShot, from: Vector2, way: Vector2) -> void:
	shot.at = from
	shot.way = way.normalized()
	if shot.kind:
		shot.color = color_of(shot.kind)
	shots.append(shot)


func _step_shots(delta: float) -> void:
	if shots.is_empty():
		return
	for shot: FightShot in shots.duplicate():
		if shot.turns > 0.0:
			var to: RefCounted = null
			if shot.by_hero:
				to = _nearest(shot.at)
			elif hero.health > 0:
				to = hero
			if to:
				var most := deg_to_rad(shot.turns) * delta
				shot.way = shot.way.rotated(clampf(shot.way.angle_to(to.at - shot.at), -most, most))
		var next := shot.at + shot.way * shot.speed * delta
		shot.gone += shot.speed * delta
		if is_blocked.is_valid() and is_blocked.call(next):
			if shot.bounces <= 0:
				_end_shot(shot)
				continue
			shot.bounces -= 1
			shot.struck.clear()
			var sideways: bool = is_blocked.call(Vector2(next.x, shot.at.y))
			var upright: bool = is_blocked.call(Vector2(shot.at.x, next.y))
			shot.way = Vector2(-shot.way.x if sideways or not upright else shot.way.x, -shot.way.y if upright or not sideways else shot.way.y)
			continue
		shot.at = next
		if shot.by_hero:
			_hit_foes(shot)
		elif hero.health > 0 and shot.at.distance_to(hero.at) < shot.size + hero.body and hero.state != HeroBrain.State.DODGE:
			# A dodging player lets it fly past.
			_hit_hero(shot)
		if shot.gone > shot.reach and shots.has(shot):
			_end_shot(shot)


func _hit_hero(shot: FightShot) -> void:
	var foe := shot.by as EnemyBrain
	if hurt_hero(shot.damage, shot.kind, shot.way * shot.push, shot.what, foe):
		if shot.counts_as_hit:
			landed[shot.what] = landed.get(shot.what, 0) + 1
		give(hero, shot.effect, shot.effect_chance)
		if foe and shot.counts_as_hit:
			run(foe.def.powers, FightPower.When.HITS, foe, hero.at, hero)
	_end_shot(shot)


func _hit_foes(shot: FightShot) -> void:
	for foe: EnemyBrain in foes.duplicate():
		if foe.is_untouchable() or shot.struck.has(foe) or shot.at.distance_to(foe.at) > shot.size + foe.def.body:
			continue
		shot.struck.append(foe)
		if hurt_foe(foe, shot.damage, shot.kind, shot.way * shot.push, shot.what, shot.critical):
			give(foe, shot.effect, shot.effect_chance)
			if shot.counts_as_hit:
				_after_hit(foe, shot.critical)
		if shot.pierces <= 0:
			_end_shot(shot)
			return
		shot.pierces -= 1


func _end_shot(shot: FightShot) -> void:
	if not shots.has(shot):
		return
	shots.erase(shot)
	if shot.blast > 0.0:
		blast(shot.at, shot.blast, shot.damage, shot.kind, shot.push, shot.effect, shot.what, shot.by_hero, shot.struck)


func _nearest(to: Vector2, but := []) -> EnemyBrain:
	var best: EnemyBrain = null
	for foe in foes:
		if not foe.is_untouchable() and not but.has(foe) and (best == null or foe.at.distance_squared_to(to) < best.at.distance_squared_to(to)):
			best = foe
	return best


# --- Blasts and places on the floor -------------------------------------------


## but: those who have had their share already.
func blast(at: Vector2, radius: float, damage: float, kind: String, push: float, effect: String, what: String, by_hero: bool, but := []) -> void:
	show({"kind": "blast", "at": at, "radius": radius, "left": 0.35, "color": color_of(kind) if kind else BattleLists.color_of("")})
	blasted.emit(at, radius)
	if by_hero:
		for foe: EnemyBrain in foes.duplicate():
			if not foe.is_untouchable() and not but.has(foe) and foe.at.distance_to(at) < radius + foe.def.body:
				if damage <= 0.0 or hurt_foe(foe, damage, kind, at.direction_to(foe.at) * push, what, false, false):
					give(foe, effect)
	elif hero.at.distance_to(at) < radius + hero.body and not hero.is_safe():
		if damage <= 0.0 or hurt_hero(damage, kind, at.direction_to(hero.at) * push, what):
			landed[what] = landed.get(what, 0) + 1
			give(hero, effect)


func _step_marks(delta: float) -> void:
	if marks.is_empty():
		return
	for mark: Dictionary in marks.duplicate():
		mark["left"] -= delta
		if mark["left"] > 0.0:
			continue
		blast(mark["at"], mark["radius"], mark["damage"], mark["damage_kind"], mark["push"], mark["effect"], mark["what"], mark["by_hero"])
		if mark["stays"] > 0.0:
			# Again and again, as long as it stays.
			mark["left"] = maxf(rule("floor_hurts_every"), 0.05)
			mark["stays"] -= mark["left"]
			mark["push"] = 0.0
			mark["is_hot"] = true
		else:
			marks.erase(mark)


func mark(at: Vector2, radius: float, wait: float, damage: float, kind: String, push: float, effect: String, what: String, by_hero := false, stays := 0.0) -> void:
	marks.append({"at": at, "radius": radius, "left": wait, "whole": maxf(wait, 0.01), "damage": damage, "damage_kind": kind, "push": push, "effect": effect, "what": what, "by_hero": by_hero, "stays": stays, "is_hot": false})


# --- What the enemies do ------------------------------------------------------


func _on_attack(foe: EnemyBrain, attack: EnemyAttack) -> void:
	used[attack.name] = used.get(attack.name, 0) + 1
	run(foe.def.powers, FightPower.When.STARTS, foe, foe.at, hero)


func _on_hit(foe: EnemyBrain, attack: EnemyAttack, way: Vector2) -> void:
	if hurt_hero(attack.damage * foe.strength(), attack.damage_kind, way * attack.push, attack.name, foe) or (attack.damage == 0 and not hero.is_safe()):
		landed[attack.name] = landed.get(attack.name, 0) + 1
		give(hero, attack.effect, attack.effect_chance)
		run(foe.def.powers, FightPower.When.HITS, foe, hero.at, hero)


func _on_touched(foe: EnemyBrain, way: Vector2) -> void:
	if hero.is_safe() or foe.effects.is_stopped():
		return
	if foe.def.touch_damage <= 0 or hurt_hero(foe.def.touch_damage * foe.strength(), foe.def.touch_kind, way * rule("touch_push"), "Touching it", foe):
		give(hero, foe.def.touch_effect)


func _on_shoots(foe: EnemyBrain, attack: EnemyAttack, way: Vector2) -> void:
	var shot := FightShot.from_attack(attack)
	shot.by = foe
	shot.damage = attack.damage * foe.strength()
	shoot(shot, foe.at + way * foe.def.body, way)


func _on_casts(foe: EnemyBrain, attack: EnemyAttack) -> void:
	match attack.does():
		EnemyAttack.Kind.SUMMON:
			call_foes(attack.enemy, attack.shots, attack.most, foe.at, foe.def.body)
			return
		EnemyAttack.Kind.HEAL:
			show({"kind": "blast", "at": foe.at, "radius": attack.reach, "left": 0.4, "color": attack.warning_color()})
			for friend in friends_of(foe, attack.reach, true):
				heal(friend, roundi(attack.damage * foe.strength()))
				give(friend, attack.effect, attack.effect_chance)
			return
	for i in attack.shots:
		var at := hero.at
		for again in 6:
			if i > 0:
				at = hero.at + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * attack.mark_spread
			if i == 0 or not is_blocked.is_valid() or not is_blocked.call(at):
				break
		mark(at, attack.mark_size, attack.mark_time, attack.damage * foe.strength(), attack.damage_kind, attack.push, attack.effect, attack.name, false, attack.mark_stays)


func _on_phase(foe: EnemyBrain, phase: EnemyPhase) -> void:
	if phase.text:
		told.emit(phase.text)
	if MadeLists.value(BattleLists.SIGNS, "phase", "shown"):
		show({"kind": "blast", "at": foe.at, "radius": foe.def.body * 3.0, "left": 0.5, "color": phase.color if phase.color.a > 0.0 else MadeLists.value(BattleLists.SIGNS, "phase", "color")})
	for power: FightPower in phase.begins:
		if power:
			_do(power, foe, foe.at, hero)


func _on_notices(foe: EnemyBrain) -> void:
	sign_at("noticed", foe.at - Vector2(0, foe.def.high()))
	if foe.def.sound_notices:
		plays.emit(foe.def.sound_notices, foe.at)
	run(foe.def.powers, FightPower.When.SEES, foe, foe.at, hero)
	var together: bool = foe.def.family and MadeLists.value(EnemyLists.FAMILIES, foe.def.family, "helps")
	if foe.def.calls > 0.0 or together:
		for other in foes:
			if other != foe and (other.at.distance_to(foe.at) <= foe.def.calls or together and other.def.family == foe.def.family):
				other.notice()


func _on_gives_up(foe: EnemyBrain) -> void:
	run(foe.def.powers, FightPower.When.LOSES_YOU, foe, foe.at, hero)


func _on_appears(foe: EnemyBrain, from: Vector2) -> void:
	_flash("called", from, foe.def.body * 2.0)
	_flash("called", foe.at, foe.def.body * 2.0)


## Is anybody there whom this attack would heal?
func _is_useful(foe: EnemyBrain, attack: EnemyAttack) -> bool:
	var effect := EffectDef.read(attack.effect)
	return friends_of(foe, attack.reach, true).any(func(friend: EnemyBrain) -> bool: return friend.health < friend.def.most_health() or effect and not friend.effects.has(effect))


## Living enemies within this distance of one of them.
func friends_of(foe: EnemyBrain, radius: float, with_itself := false) -> Array[EnemyBrain]:
	return living().filter(func(other: EnemyBrain) -> bool: return with_itself if other == foe else other.at.distance_to(foe.at) <= radius + other.def.body)


func call_foes(key: String, count: int, most: int, at: Vector2, body: float) -> void:
	var def := EnemyDef.read(key)
	if def == null:
		return
	var there := living().filter(func(foe: EnemyBrain) -> bool: return foe.def == def).size()
	for i in mini(count, most - there):
		var place := at
		for again in 8:
			place = at + Vector2.from_angle(randf() * TAU) * (body + def.body + 8.0 + again * 4.0)
			if not is_blocked.is_valid() or not is_blocked.call(place):
				break
			place = at
		_flash("called", place, def.body * 2.0)
		summoned.emit(def, place)


# --- Powers -------------------------------------------------------------------


func _on_blocked() -> void:
	sign_at("blocked", hero.at - Vector2(0, 36))
	run(hero.kit.powers, FightPower.When.BLOCKS, hero, hero.at, _nearest(hero.at))


func _on_dodged() -> void:
	run(hero.kit.powers, FightPower.When.DODGES, hero, hero.at, _nearest(hero.at))


func _step_powers(delta: float) -> void:
	if hero.kit.powers:
		_step_powers_of(hero, hero.kit.powers, delta)
	for i in foes.size():
		var foe := foes[i] if i < foes.size() else null
		if foe and (foe.def.powers or foe.rests) and foe.state != EnemyBrain.State.DEAD and foe.state != EnemyBrain.State.CALM:
			_step_powers_of(foe, foe.def.powers, delta)


func _step_powers_of(who: RefCounted, powers: Array, delta: float) -> void:
	for power: FightPower in who.rests:
		who.rests[power] -= delta
	for power: FightPower in powers:
		if power == null or power.on() != FightPower.When.EVERY:
			continue
		if not who.rests.has(power):
			who.rests[power] = power.seconds
		elif who.rests[power] <= 0.0 and who.health > 0 and (who != hero or is_anybody_left()):
			if _use(power, who, who.at, hero if who != hero else _nearest(hero.at)):
				who.rests[power] = maxf(power.seconds, 0.1)


## Everything that happens now. by: whose powers. other: whom it is about; may be null.
func run(powers: Array, when: String, by: RefCounted, at: Vector2, other: RefCounted) -> void:
	if powers.is_empty() or _depth > int(rule("power_chain")):
		return
	_depth += 1
	for power: FightPower in powers:
		if power and power.on() == when:
			_use(power, by, at, other)
	_depth -= 1


## For your own code: sets off the powers whose moment has this key and happens when code tells it to.
## who: the brain of an enemy or of the player.
func happens(moment: String, who: RefCounted) -> void:
	var powers: Array = hero.kit.powers if who == hero else who.def.powers
	run(powers.filter(func(power: FightPower) -> bool: return power and power.when == moment), FightPower.When.CODE, who, who.at, hero if who != hero else _nearest(hero.at))


## Returns true if it happened.
func _use(power: FightPower, by: RefCounted, at: Vector2, other: RefCounted) -> bool:
	var is_again := power.on() == FightPower.When.EVERY
	if not is_again and by.rests.get(power, 0.0) > 0.0:
		return false
	if power.below < 1.0:
		var whole: float = maxf(hero.numbers["max_health"], 1.0) if by == hero else by.def.most_health()
		if by.health / whole > power.below:
			return false
	if power.nth() > 1:
		by.counts[power] = by.counts.get(power, 0) + 1
		if by.counts[power] % power.nth():
			return is_again
	if power.chance < 1.0 and randf() > power.chance:
		return is_again
	if power.rest > 0.0 and not is_again:
		by.rests[power] = power.rest
	_do(power, by, at, other)
	return true


func _do(power: FightPower, by: RefCounted, at: Vector2, other: RefCounted) -> void:
	var by_hero := by == hero
	var strength: float = 1.0 if by_hero else by.strength()
	var what := power.what()
	if power.text:
		told.emit(power.text)
	if power.sound:
		plays.emit(power.sound, at)
	match power.action():
		FightPower.Does.EFFECT:
			match power.whom():
				FightPower.To.SELF:
					give(by, power.effect)
				FightPower.To.OTHER:
					give(other, power.effect)
				FightPower.To.AROUND:
					blast(at, power.radius, 0.0, power.kind, 0.0, power.effect, what, by_hero)
				_:
					for friend in _friends_for(power, by):
						give(friend, power.effect)
		FightPower.Does.HEAL:
			if by_hero or power.whom() not in [FightPower.To.FRIENDS, FightPower.To.ALL_FRIENDS]:
				heal(by, power.amount)
			else:
				for friend in _friends_for(power, by):
					heal(friend, power.amount)
		FightPower.Does.BLAST:
			if power.wait > 0.0:
				mark(at, power.radius, power.wait, power.amount * strength, power.kind, power.push, power.effect, what, by_hero)
			else:
				blast(at, power.radius, power.amount * strength, power.kind, power.push, power.effect, what, by_hero)
		FightPower.Does.SHOTS:
			var way: Vector2 = by.facing
			if other and other.at.distance_squared_to(by.at) > 4.0:
				way = by.at.direction_to(other.at)
			for one in FightShot.ways(way, power.count, power.angle):
				var shot := FightShot.from_power(power)
				shot.by = by
				shot.by_hero = by_hero
				shot.damage *= strength
				shoot(shot, by.at + one * (hero.body if by_hero else by.def.body), one)
		FightPower.Does.CHAIN:
			_chain(power, by, at, other as EnemyBrain, what)
		FightPower.Does.SUMMON:
			if not by_hero:
				call_foes(power.enemy, power.count, power.most, by.at, by.def.body)
		FightPower.Does.TURN:
			var next := EnemyDef.read(power.enemy)
			if not by_hero and by.health > 0 and next:
				_flash("called", by.at, next.body * 2.5)
				by.become(next)
		FightPower.Does.JUMP_AWAY:
			if not by_hero and by.health > 0:
				by.appear(by.free_place(by.at, power.radius * 0.5, power.radius))
		FightPower.Does.CHANGE:
			if power.change:
				changes.emit(power.change)


func _friends_for(power: FightPower, by: RefCounted) -> Array[EnemyBrain]:
	return friends_of(by, power.radius, power.whom() == FightPower.To.ALL_FRIENDS) if by != hero else [] as Array[EnemyBrain]


## Lightning: from the first to the next one within its radius, and so on.
func _chain(power: FightPower, by: RefCounted, at: Vector2, first: EnemyBrain, what: String) -> void:
	if by != hero:
		return
	var done := []
	var from: Vector2 = at if first else by.at
	# The one that was just hit is where it begins, not whom it hits.
	if first:
		done.append(first)
	for i in power.count:
		var next := _nearest(from, done)
		if next == null or next.at.distance_to(from) > power.radius + next.def.body:
			return
		done.append(next)
		show({"kind": "bolt", "at": from, "to": next.at, "left": 0.25, "color": color_of(power.kind) if power.kind else Color("#fff1a8")})
		from = next.at
		if power.amount <= 0 or hurt_foe(next, power.amount, power.kind, Vector2.ZERO, what, false, false):
			give(next, power.effect)


# --- To be seen ---------------------------------------------------------------


func color_of(kind: String) -> Color:
	return BattleLists.color_of(kind)


## Transparent if it has no kind: then the sign has its own color.
func kind_color(kind: String) -> Color:
	return color_of(kind) if kind else Color(0, 0, 0, 0)


func show(sight: Dictionary) -> void:
	if shows:
		sight["whole"] = sight["left"]
		sights.append(sight)


func _flash(sign: String, at: Vector2, radius: float) -> void:
	if shows and MadeLists.value(BattleLists.SIGNS, sign, "shown"):
		show({"kind": "blast", "at": at, "radius": radius, "left": 0.3, "color": MadeLists.value(BattleLists.SIGNS, sign, "color")})


## A number or a word over somebody; which ones, and how they look, is in BattleLists.SIGNS.
## with: the number or the name in it. color: instead of its own; transparent: its own.
func sign_at(key: String, at: Vector2, with: Variant = null, color := Color(0, 0, 0, 0), big := false) -> void:
	var sound: String = MadeLists.value(BattleLists.SIGNS, key, "sound")
	if sound:
		heard.emit(sound)
	if not shows or not MadeLists.value(BattleLists.SIGNS, key, "shown"):
		return
	var text: String = MadeLists.value(BattleLists.SIGNS, key, "text")
	text = text.replace("%d", str(with)).replace("%s", str(with))
	if color.a <= 0.0:
		color = MadeLists.value(BattleLists.SIGNS, key, "color")
	show({"kind": "text", "at": at + Vector2(randf_range(-8, 8), 0), "text": text, "color": color, "left": MadeLists.value(BattleLists.SIGNS, key, "seconds"),
		"size": MadeLists.value(BattleLists.SIGNS, key, "big" if big else "size"), "rises": MadeLists.value(BattleLists.SIGNS, key, "rises")})
