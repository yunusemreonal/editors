@tool
class_name DungeonThing
extends Resource
## Something standing in a room: an enemy, a chest, a torch...

enum Kind {
	ENEMY, ## A file of res://enemies/.
	CHEST, ## Changes values of the game when it is opened: coins +10.
	POT, ## Breaks; there may be something in it.
	TORCH, ## Light. On a wall it hangs, elsewhere it stands.
	START, ## The player begins here.
	STAIRS, ## The way to the next dungeon.
	SWITCH, ## Opens the gates of its color when somebody steps on it.
	GATE, ## Bars in the way.
	ARROWS, ## A hole in the wall that shoots arrows.
	SIGN, ## Shows a text to whoever comes near.
	PICTURE, ## Anything else to look at: a table, bones, a carpet.
}

const KIND_NAMES := ["Enemy", "Chest", "Pot", "Torch", "Start", "Stairs", "Switch", "Gate", "Arrows", "Sign", "Picture"]
## Switches open the gates of the same color. 0: the gate opens when all enemies are dead.
const CIRCUIT_NAMES := ["When all are dead", "Orange", "Blue", "Purple", "Green"]
const CIRCUIT_COLORS: Array[Color] = [Color.WHITE, Color("#f0a04b"), Color("#5cb8e8"), Color("#b184e0"), Color("#8fd07a")]

@export var kind := Kind.ENEMY
## Cell of the room.
@export var at := Vector2i.ZERO
## For an enemy: its key.
@export var enemy := ""
## For an enemy: 1 is there from the beginning, 2 comes when all of 1 are dead, and so on.
@export_range(1, 20, 1, "or_greater") var wave := 1
## For a chest: what is in it.
@export var gives: Array[ValueChange] = []
## 1: always there, 0.5: in half of the games. The same room is then a little different each time.
@export_range(0.0, 1.0, 0.05) var chance := 1.0

@export_group("Switch, gate, arrows")
## Number of the color, see CIRCUIT_NAMES.
@export var circuit := 1
## Switch: goes back after this many seconds; 0: stays down. Arrows: seconds between two of them.
@export_range(0.0, 60.0, 0.1, "or_greater") var seconds := 0.0

@export_group("Sign, picture")
@export_multiline var text := ""
@export var picture: Texture2D
## Height of the picture, in cells.
@export_range(0.2, 6.0, 0.1, "or_greater") var tall := 1.0
## Nobody can walk through it.
@export var solid := false
## Lies flat on the floor; everybody walks over it.
@export var flat := false
