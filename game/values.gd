extends "res://addons/ui_kit/scripts/store.gd"
## All values of the game. Reachable from any code as "Game": Game.money += 50
## To change them, open the game/values.tscn scene and select the "Game" node; they are all in the Inspector.

## Values a unit can cost (and that a top bar could show).
const TOP_BAR := ["money", "workers"]

## Name and icon shown on screen. A value not listed here is shown with its own name.
const LOOKS := {
}

@export var money := 100
## People who can work or join the army.
@export var workers := 3000

@export_group("Research")
## Days of research done per day (1 = as written in the technology).
@export_range(0.0, 10.0, 0.05, "or_greater") var research_speed := 1.0

@export_group("Army")
## Units that can be trained at the same time.
@export var training_places := 2

@export_group("Battle")
## How much chance decides (0.2 = up to 20% better or worse than usual).
@export_range(0.0, 0.9, 0.05) var battle_luck := 0.2
## Strength left in a unit that is almost destroyed (0.2 = 20%). At full health it is always 100%.
@export_range(0.0, 1.0, 0.05) var battle_worn_strength := 0.2
## A side runs away when this share of its health is left.
@export_range(0.0, 0.9, 0.05) var battle_retreat := 0.3
## If nobody has run away after this many rounds, nobody wins.
@export_range(1, 200, 1) var battle_rounds := 40
## Minutes in a round. Decides how far units walk between two shots.
@export_range(1, 120, 1) var battle_round_minutes := 15

@export_group("Events")
## At least this many days pass between two events that come by chance.
@export_range(0, 200, 1, "or_greater") var days_between_events := 10

@export_group("Bag")
## What the player carries: item -> how many. Items are files in res://items/.
@export var bag := {}

@export_group("Time")
@export var day := 1
## 13.5 = half past one.
@export_range(0.0, 24.0, 0.25) var hour := 8.0
## Minutes of the game that pass in a second.
@export_range(0.0, 60.0, 0.5) var minutes_per_second := 4.0
## Hour of the morning after sleeping.
@export_range(0.0, 24.0, 0.25) var wakes_up_at := 6.0
@export var raining := false

@export_group("Friendship")
## Points needed for each level.
@export var friendship_levels := {"Stranger": 0, "Acquaintance": 20, "Friend": 50, "Close friend": 80}
@export var friendship_max := 100
## For the first conversation of a day.
@export var friendship_for_talking := 2
@export var gifts_per_day := 1
@export var gift_loved := 15
@export var gift_liked := 8
@export var gift_neutral := 2
@export var gift_disliked := -8

## Paid for the army every day. Computed by the game, do not set it.
var army_upkeep := 0
