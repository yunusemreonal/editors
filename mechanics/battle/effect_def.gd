@tool
class_name EffectDef
extends Resource
## Something that is on the player or an enemy for a while: burning, poison, frozen, haste...
## The file name is its key: res://effects/burning.tres -> "burning". Edited in the Items screen, tab Effects.

const FOLDER := "res://effects/"

@export var name := "New effect"
@export var icon: Texture2D
@export var color := Color("#f7a63b")
@export_multiline var text := ""
@export_range(0.1, 120.0, 0.1, "or_greater") var seconds := 4.0
## How many times it can be on somebody at once. Each one makes it stronger, and the time begins anew.
@export_range(1, 20, 1, "or_greater") var most := 1

@export_group("Again and again")
## Damage each time; less than 0 heals. Armor does not help against it.
@export var damage := 0
@export_range(0.1, 30.0, 0.1, "or_greater") var every := 1.0
## Kind of the damage, from Game.damage_kinds.
@export var kind := ""
## Also gives it to others who are this close, in pixels. 0: it stays with one.
@export var spreads := 0.0

@export_group("As long as it lasts")
## × speed of walking.
@export_range(0.0, 5.0, 0.05) var walk := 1.0
## Cannot do anything at all.
@export var stops := false
## × damage it takes, × damage it does.
@export_range(0.0, 10.0, 0.05) var takes := 1.0
@export_range(0.0, 10.0, 0.05) var does := 1.0
## × speed of its attacks.
@export_range(0.1, 5.0, 0.05) var tempo := 1.0

@export_group("Turns into")
## Once it is there as often as it can be, it goes and this one comes ("cold" three times: "frozen").
@export var becomes := ""


func id() -> String:
	return resource_path.get_file().get_basename()


static func read(key: String) -> EffectDef:
	var path := FOLDER + key + ".tres"
	return load(path) as EffectDef if key and ResourceLoader.exists(path) else null


static func all() -> Dictionary[String, EffectDef]:
	var result: Dictionary[String, EffectDef] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as EffectDef if file.ends_with(".tres") else null
			if def:
				result[file.get_basename()] = def
	return result


## Is it good for the one who has it?
func is_good() -> bool:
	return not stops and damage <= 0 and walk >= 1.0 and takes <= 1.0 and does >= 1.0 and tempo >= 1.0


## All of its damage, if it is given once.
func whole_damage() -> int:
	return damage * floori(seconds / maxf(every, 0.1) + 0.001)


## "2 Fire damage every 1 s, walks at 60%, for 4 s"
func words() -> String:
	var parts := PackedStringArray()
	if damage > 0:
		parts.append("%d %sdamage every %s s" % [damage, kind + " " if kind else "", ValueList.short(every)])
	elif damage < 0:
		parts.append("%d health every %s s" % [-damage, ValueList.short(every)])
	if stops:
		parts.append("cannot move")
	elif walk != 1.0:
		parts.append("walks at %d%%" % roundi(walk * 100.0))
	if tempo != 1.0:
		parts.append("attacks at %d%% speed" % roundi(tempo * 100.0))
	if takes != 1.0:
		parts.append("takes %d%% damage" % roundi(takes * 100.0))
	if does != 1.0:
		parts.append("does %d%% damage" % roundi(does * 100.0))
	if parts.is_empty():
		parts.append("nothing")
	return "%s, for %s s" % [", ".join(parts), ValueList.short(seconds)]


func problems() -> PackedStringArray:
	var result := PackedStringArray()
	if damage == 0 and not stops and walk == 1.0 and takes == 1.0 and does == 1.0 and tempo == 1.0 and becomes == "":
		result.append("It does nothing yet.")
	if damage != 0 and every > seconds:
		result.append("It is over after %s s, before its damage comes for the first time (every %s s)." % [ValueList.short(seconds), ValueList.short(every)])
	if becomes and read(becomes) == null:
		result.append("It turns into \"%s\", which does not exist." % becomes)
	elif becomes == id() and becomes:
		result.append("It turns into itself.")
	elif becomes and most < 2:
		result.append("It turns into \"%s\" at once, because it can only be there once. Let it add up." % read(becomes).name)
	if stops and seconds > 3.0:
		result.append("Being unable to move for %s s feels long; on the player it is hardly fair." % ValueList.short(seconds))
	return result
