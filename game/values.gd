extends "res://addons/ui_kit/scripts/store.gd"
## All values of the game. Reachable from any code as "Game": Game.money += 50
## To change them, open the game/values.tscn scene and select the "Game" node; they are all in the Inspector.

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
## The defender's damage is multiplied by this.
@export_range(0.5, 3.0, 0.05) var battle_defender_bonus := 1.15
## A side runs away when this share of its health is left.
@export_range(0.0, 0.9, 0.05) var battle_retreat := 0.3
## If nobody has run away after this many rounds, nobody wins.
@export_range(1, 200, 1) var battle_rounds := 40

@export_group("Events")
## At least this many days pass between two events that come by chance.
@export_range(0, 200, 1, "or_greater") var days_between_events := 10

## Paid for the army every day. Computed by the game, do not set it.
var army_upkeep := 0
