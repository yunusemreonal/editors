@tool
class_name FightPower
extends Resource
## "When this happens, that happens": hits burn, a kill explodes, every 5 seconds two bats come.
## Items, sets, enemies and the phases of enemies all have these.

enum When {
	HITS, ## Its attack hit somebody.
	CRITICAL, ## The player landed a critical hit.
	KILLS,
	HURT, ## It was hit.
	BLOCKS, ## The player blocked a hit.
	DODGES, ## The player dodges.
	DIES,
	SEES, ## The enemy noticed the player.
	EVERY, ## Again and again.
	USED, ## The item was used up.
}
enum Does {
	EFFECT,
	HEAL,
	BLAST, ## Hurts everybody around.
	SHOTS,
	CHAIN, ## Lightning that jumps from one to the next.
	SUMMON,
}
enum To { OTHER, SELF, AROUND }

const WHEN_NAMES := ["it hits", "it lands a critical hit", "it kills", "it is hurt", "it blocks a hit", "it dodges", "it dies", "it notices the player", "again and again", "it is used"]
const YOU_NAMES := ["you hit", "you land a critical hit", "you kill", "you are hurt", "you block a hit", "you dodge", "you die", "somebody sees you", "again and again", "you use it"]
const DOES_NAMES := ["Give an effect", "Heal itself", "Blast", "Shots", "Lightning", "Call enemies"]
const TO_NAMES := ["the other one", "itself", "everybody around"]
## What makes sense for whom.
const WHEN_ITEM := [When.HITS, When.CRITICAL, When.KILLS, When.HURT, When.BLOCKS, When.DODGES, When.EVERY]
const WHEN_ENEMY := [When.HITS, When.HURT, When.DIES, When.SEES, When.EVERY]
const DOES_ITEM := [Does.EFFECT, Does.HEAL, Does.BLAST, Does.SHOTS, Does.CHAIN]
const DOES_ENEMY := [Does.EFFECT, Does.HEAL, Does.BLAST, Does.SHOTS, Does.SUMMON]

@export var when := When.HITS
@export_range(0.0, 1.0, 0.01) var chance := 1.0
## Again and again: seconds in between.
@export var seconds := 5.0
## Only if its health is at most this share. 1: always.
@export_range(0.0, 1.0, 0.05) var below := 1.0
## Not again for this many seconds.
@export var rest := 0.0

@export var does := Does.EFFECT
@export var to := To.OTHER
## Key of a file in res://effects/. Blast, shots and lightning may give one, too.
@export var effect := ""
## Health or damage.
@export var amount := 1
## Kind of the damage, from Game.damage_kinds.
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


## "When it hits (25%): Burning on the other one". who: "it", or "you" for the player.
func words(who := "it") -> String:
	var start: String = ("Every %s s" % ValueList.short(seconds)) if when == When.EVERY else "When " + (YOU_NAMES if who == "you" else WHEN_NAMES)[when]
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
	var hurts := "%d %sdamage" % [amount, kind + " " if kind else ""]
	match does:
		Does.EFFECT:
			var name := given.name if given else "(choose an effect)"
			if to == To.AROUND:
				return "%s on everybody within %d px" % [name, roundi(radius)]
			return "%s on %s" % [name, "the other one" if to == To.OTHER else who]
		Does.HEAL:
			return "+%d health" % amount
		Does.BLAST:
			return "a blast, %s%s within %d px" % [hurts, with, roundi(radius)]
		Does.SHOTS:
			return "%d shot%s, %s%s" % [count, "" if count == 1 else "s", hurts, with]
		Does.CHAIN:
			return "lightning that jumps to %d, %s%s" % [count, hurts, with]
	var called := EnemyDef.read(enemy)
	return "calls %d %s" % [count, called.name if called else "(choose an enemy)"]


## for_enemy: an enemy has it.
func problems(for_enemy: bool) -> PackedStringArray:
	var result := PackedStringArray()
	if does == Does.EFFECT and EffectDef.read(effect) == null:
		result.append("A power has no effect to give; choose one, or make one in the Effects tab of the Items screen.")
	if does == Does.SUMMON and EnemyDef.read(enemy) == null:
		result.append("A power calls no enemy; choose one.")
	if does != Does.EFFECT and does != Does.SUMMON and amount <= 0 and effect == "":
		result.append("\"%s\" does nothing: its number is 0." % DOES_NAMES[does])
	if chance <= 0.0:
		result.append("A power never happens: its chance is 0%.")
	if for_enemy and when in [When.HITS, When.EVERY] and does == Does.BLAST and wait < 0.25 and when == When.EVERY:
		result.append("A blast comes without a warning; let it wait for at least 0.4 s.")
	return result
