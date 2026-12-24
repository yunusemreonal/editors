@tool
class_name SoundDef
extends Resource
## One moment of the game and what is heard then. The file name is its key:
## res://sounds/train_leaves.tres → Sounds.play("train_leaves")
## Edited in the Sounds screen of the editor; every setting is also here, in the Inspector.

## When it plays.
enum When {
	CODE, ## The code calls Sounds.play("key") or Sounds.loop("key", true).
	BUTTON, ## A button is pressed.
	WINDOW_OPENS, ## A window opens.
	WINDOW_CLOSES, ## A window closes.
	VALUE_UP, ## A value of the game goes up.
	VALUE_DOWN, ## A value of the game goes down.
	MUSIC, ## Plays in the background, one file after another.
}

## Note to yourself.
@export var about := ""
@export var when := When.CODE
## Sound files. If there is more than one, a different one is picked each time.
@export var files: Array[AudioStream] = []
@export_range(0, 100, 1) var volume := 70.0
## 1: as recorded, 2: an octave higher, 0.5: an octave lower.
@export_range(0.25, 4.0, 0.05) var pitch := 1.0
## Changes the pitch a little each time so that a repeated sound does not get tiring. 0: always the same.
@export_range(0.0, 0.5, 0.01) var variation := 0.0
## It does not play again before this many seconds pass.
@export_range(0.0, 60.0, 0.05, "or_greater") var rest := 0.0
## For "A button is pressed": names of the button nodes, separated by commas. Empty: all buttons.
@export var buttons := ""
## For "A value goes up / down": name of the value in res://game/values.gd.
@export var value := ""
## For music: the scene it plays in. Empty: everywhere.
@export_file("*.tscn") var scene := ""


## Key: the file name.
func id() -> String:
	return resource_path.get_file().get_basename()
