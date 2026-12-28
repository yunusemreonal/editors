@tool
class_name FightPower
extends MadeThing
## "When this happens, that happens": hits burn, a kill explodes, every 5 seconds two bats come.
## Items, sets, enemies and the phases of enemies all have these.

## What can set a power off; the moments themselves are in BattleLists.MOMENTS.
class When:
	const HITS := "hits" ## Its attack hit somebody.
	const CRITICAL := "critical" ## The player landed a critical hit.
	const KILLS := "kills"
	const HURT := "hurt" ## It was hit.
	const BLOCKS := "blocks" ## The player blocked a hit.
	const DODGES := "dodges" ## The player dodges.
	const DIES := "dies"
	const SEES := "sees" ## The enemy noticed the player.
	const EVERY := "every" ## Again and again.
	const USED := "used" ## The item was used up.
	const STARTS := "starts" ## An attack begins.
	const SHIELDED := "shielded" ## A shield stopped a hit.
	const FRIEND_DIES := "friend_dies"
	const LOSES_YOU := "loses_you" ## The enemy gave up.
	const CODE := "code"

## What a power can do; the actions themselves are in BattleLists.ACTIONS.
class Does:
	const EFFECT := "effect"
	const HEAL := "heal"
	const BLAST := "blast" ## Hurts everybody around.
	const SHOTS := "shots"
	const CHAIN := "chain" ## Lightning that jumps from one to the next.
	const SUMMON := "summon"
	const TURN := "turn" ## Becomes another enemy.
	const JUMP_AWAY := "jump_away"
	const SAY := "say"
	const CHANGE := "change"

## Whom it is for; the choices themselves are in BattleLists.TARGETS.
class To:
	const OTHER := "other"
	const SELF := "self"
	const AROUND := "around"
	const FRIENDS := "friends"
	const ALL_FRIENDS := "all_friends"

## Files of the first version kept numbers.
const OLD_WHEN := ["hits", "critical", "kills", "hurt", "blocks", "dodges", "dies", "sees", "every", "used"]
const OLD_DOES := ["effect", "heal", "blast", "shots", "chain", "summon"]
const OLD_TO := ["other", "self", "around"]

## Key of BattleLists.MOMENTS.
@export_storage var when: Variant = "hits":
	set(to):
		when = _key(to, OLD_WHEN)
@export_range(0.0, 1.0, 0.01) var chance := 1.0
## Again and again: seconds in between.
@export var seconds := 5.0
## Only if its health is at most this share. 1: always.
@export_range(0.0, 1.0, 0.05) var below := 1.0
## Not again for this many seconds.
@export var rest := 0.0

## Key of BattleLists.ACTIONS.
@export_storage var does: Variant = "effect":
	set(what_it_does):
		does = _key(what_it_does, OLD_DOES)
## Key of BattleLists.TARGETS.
@export_storage var to: Variant = "other":
	set(whom):
		to = _key(whom, OLD_TO)
## Key of a file in res://effects/. Blast, shots and lightning may give one, too.
@export var effect := ""
## Health or damage.
@export var amount := 1
## Kind of the damage, from BattleLists.DAMAGE.
@export var kind := ""
@export var radius := 90.0
@export var push := 40.0
## Blast: it is announced this many seconds before.
@export var wait := 0.0
## Shots, jumps of the lightning, or enemies.
@export_range(1, 24, 1, "or_greater") var count := 1
## Shots: spread in degrees. 360: in all directions.
@export_range(0.0, 360.0, 1.0) var angle := 40.0
@export var speed := 320.0
@export var reach := 350.0
@export var size := 7.0
## Degrees per second it turns to whom it wants to hit.
@export var turns := 0.0
@export var picture: Texture2D
## Key of a file in res://enemies/.
@export var enemy := ""
## Not more of them at once.
@export var most := 4
## What the player reads. Every power can have one.
@export var text := ""
@export var change: ValueChange
@export var sound: AudioStream


static func _key(from: Variant, old: Array) -> String:
	return old[clampi(from, 0, old.size() - 1)] if from is int else str(from)


## What sets it off: one of When.
func on() -> String:
	return MadeLists.value(BattleLists.MOMENTS, when, "on")


## Only every ... time.
func nth() -> int:
	return MadeLists.value(BattleLists.MOMENTS, when, "nth")


## One of Does.
func action() -> String:
	return MadeLists.value(BattleLists.ACTIONS, does, "does")


## One of To.
func whom() -> String:
	return MadeLists.value(BattleLists.TARGETS, to, "whom")


## Is the radius of any use?
func has_radius() -> bool:
	return action() in [Does.BLAST, Does.CHAIN, Does.JUMP_AWAY] or action() in [Does.EFFECT, Does.HEAL] and whom() not in [To.OTHER, To.SELF]


## "When it hits (25%): Burning on the other one". who: "it", or "you" for the player.
func words(who := "it") -> String:
	var start: String = ("Every %s s" % ValueList.short(seconds)) if on() == When.EVERY else "When " + BattleLists.words(BattleLists.MOMENTS, when, who == "you")
	var limits := PackedStringArray()
	if chance < 1.0:
		limits.append("%d%%" % roundi(chance * 100.0))
	if below < 1.0:
		limits.append("below %d%% health" % roundi(below * 100.0))
	if rest > 0.0:
		limits.append("at most every %s s" % ValueList.short(rest))
	return "%s%s: %s" % [start, " (%s)" % ", ".join(limits) if limits else "", what("yourself" if who == "you" else "itself")]


func what(who := "itself") -> String:
	var given := EffectDef.read(effect)
	var with := " and %s" % given.name if given else ""
	var hurts := "%d %sdamage" % [amount, BattleLists.damage_name(kind) + " " if kind else ""]
	var called := EnemyDef.read(enemy)
	var on_whom := who if whom() == To.SELF else BattleLists.words(BattleLists.TARGETS, to, who == "yourself")
	if whom() not in [To.OTHER, To.SELF]:
		on_whom += " within %d px" % roundi(radius) if whom() != To.AROUND else ""
	match action():
		Does.EFFECT:
			var name := given.name if given else "(choose an effect)"
			if whom() == To.AROUND:
				return "%s on everybody within %d px" % [name, roundi(radius)]
			return "%s on %s" % [name, on_whom]
		Does.HEAL:
			return "+%d health" % amount + (" for " + on_whom if whom() in [To.FRIENDS, To.ALL_FRIENDS] else "")
		Does.BLAST:
			return "a blast, %s%s within %d px" % [hurts, with, roundi(radius)]
		Does.SHOTS:
			return "%d shot%s, %s%s" % [count, "" if count == 1 else "s", hurts, with]
		Does.CHAIN:
			return "lightning that jumps to %d, %s%s" % [count, hurts, with]
		Does.TURN:
			return "turns into %s" % (called.name if called else "(choose an enemy)")
		Does.JUMP_AWAY:
			return "appears somewhere within %d px" % roundi(radius)
		Does.SAY:
			return "\"%s\"" % text
		Does.CHANGE:
			return ValueList.change_text(change, ValueList.list()) if change else "changes nothing yet"
	return "calls %d %s" % [count, called.name if called else "(choose an enemy)"]


## for_enemy: an enemy has it.
func problems(for_enemy: bool) -> PackedStringArray:
	var result := PackedStringArray()
	for pair: Array in [[when, BattleLists.MOMENTS], [does, BattleLists.ACTIONS], [to, BattleLists.TARGETS]]:
		if not MadeLists.has(pair[1], pair[0]):
			result.append("%s: \"%s\" does not exist any more." % [pair[1]["title"], pair[0]])
	var now := action()
	if now == Does.EFFECT and EffectDef.read(effect) == null:
		result.append("A power has no effect to give; choose one, or make one in the Effects tab of the Items screen.")
	if now in [Does.SUMMON, Does.TURN] and EnemyDef.read(enemy) == null:
		result.append("A power calls no enemy; choose one." if now == Does.SUMMON else "A power turns it into nothing; choose an enemy.")
	if now in [Does.HEAL, Does.BLAST, Does.SHOTS, Does.CHAIN] and amount <= 0 and effect == "":
		result.append("\"%s\" does nothing: its number is 0." % MadeLists.title(BattleLists.ACTIONS, does))
	if now == Does.SAY and text == "":
		result.append("A power should say something, but there is no text.")
	if now == Does.CHANGE and (change == null or change.value == ""):
		result.append("A power changes no value; choose one.")
	if chance <= 0.0:
		result.append("A power never happens: its chance is 0%.")
	if for_enemy and on() == When.EVERY and now == Does.BLAST and wait < EnemyLists.limit("blast") and EnemyLists.warns("blast"):
		result.append("A blast comes without a warning; let it wait for at least 0.4 s.")
	return result
