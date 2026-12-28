@tool
class_name SoundDef
extends MadeThing
## One moment of the game and what is heard then. The file name is its key:
## res://sounds/train_leaves.tres → Sounds.play("train_leaves")
## Edited in the Sounds screen of the editor; every setting is also here, in the Inspector.

const FOLDER := "res://sounds/"

## When it plays.
enum When {
	CODE, ## The code calls Sounds.play("key") or Sounds.loop("key", true).
	BUTTON, ## A button is pressed.
	WINDOW_OPENS, ## A window opens.
	WINDOW_CLOSES, ## A window closes.
	VALUE_UP, ## A value of the game goes up.
	VALUE_DOWN, ## A value of the game goes down.
	MUSIC, ## Plays in the background, one file after another.
	HOVER, ## The mouse comes over a button.
	SCENE, ## A scene opens.
	AMBIENT, ## Again and again after some seconds, by chance: birds, thunder...
	SIGNAL, ## A node of the game sends a signal.
	VALUE_OVER, ## A value reaches a limit from below.
	VALUE_UNDER, ## A value falls under a limit.
}

## Shown in the editor; empty: made from the key.
@export var name := "":
	get:
		return name if name else id().replace("_", " ").capitalize()
## Note to yourself.
@export var about := ""
## Keys from Sounds > Definitions. Empty channel: "Music" for music, otherwise "Sound".
@export var group := ""
@export var channel := ""
@export var when := When.CODE
## Sound files. If there is more than one, a different one is picked each time.
@export var files: Array[AudioStream] = []
## One after the other instead of by chance.
@export var in_turn := false
@export_range(0, 100, 1) var volume := 70.0
## 1: as recorded, 2: an octave higher, 0.5: an octave lower.
@export_range(0.25, 4.0, 0.05) var pitch := 1.0
## Changes the pitch a little each time so that a repeated sound does not get tiring. 0: always the same.
@export_range(0.0, 0.5, 0.01) var variation := 0.0
## Half tones higher each time it is heard again within a second.
@export_range(0.0, 4.0, 0.5) var climb := 0.0
## It does not play again before this many seconds pass.
@export_range(0.0, 60.0, 0.05, "or_greater") var rest := 0.0
## Heard only this often.
@export_range(0.0, 100.0, 1.0) var chance := 100.0
## So many of it can be heard at the same time; 0: no limit.
@export_range(0, 16) var most := 0
## Seconds until it starts.
@export_range(0.0, 10.0, 0.05, "or_greater") var delay := 0.0
## Seconds to become loud at the beginning, and silent when it is stopped.
@export_range(0.0, 10.0, 0.05, "or_greater") var fade_in := 0.0
@export_range(0.0, 10.0, 0.05, "or_greater") var fade_out := 0.0
## For buttons: names of the button nodes, separated by commas. Empty: all buttons.
@export var buttons := ""
## For values: name of the value in res://game/values.gd, and its limit.
@export var value := ""
@export var limit := 0.0
## For music, scenes and "again and again": the scene. Empty: everywhere.
@export_file("*.tscn") var scene := ""
## For music: seconds of silence between two pieces, and when the next piece comes (0: when this one ends).
@export_range(0.0, 600.0, 1.0, "or_greater") var gap := 0.0
@export_range(0.0, 3600.0, 1.0, "or_greater") var change_after := 0.0
## For "again and again": seconds from one time to the next, between these two.
@export_range(0.5, 600.0, 0.5, "or_greater") var every := 10.0
@export_range(0.5, 600.0, 0.5, "or_greater") var every_most := 30.0
## For signals: name of the node, the signal, and what it must send first (empty: anything).
@export var node := ""
@export var signal_name := ""
@export var sends := ""
## Heard only while this value of the game is at least / at most / exactly so much. Empty: always.
@export var asks := ""
@export_enum("at least", "at most", "exactly") var asks_how := 0
@export var asks_amount := 0.0


func channel_key() -> String:
	if channel and MadeLists.has(SoundLists.CHANNELS, channel):
		return channel
	var usual := "Music" if when == When.MUSIC else "Sound"
	return usual if MadeLists.has(SoundLists.CHANNELS, usual) else MadeLists.records(SoundLists.CHANNELS).keys()[0]


## The files that exist.
func streams() -> Array[AudioStream]:
	return files.filter(func(file: AudioStream) -> bool: return file != null)


## 0 - 1 and more, together with the volume of its group.
func loudness() -> float:
	return volume / 100.0 * float(MadeLists.value(SoundLists.GROUPS, group, "volume")) / 100.0


## The path of the scene, also if Godot wrote its uid.
func scene_path() -> String:
	return ResourceUID.uid_to_path(scene) if scene.begins_with("uid://") else scene


func asks_holds(now: float) -> bool:
	return now >= asks_amount if asks_how == 0 else now <= asks_amount if asks_how == 1 else is_equal_approx(now, asks_amount)
