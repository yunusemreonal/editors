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
## Items the player wears; they are in the bag too.
@export var worn := []
## Where something can be worn, and how many at each place.
@export var gear_slots := {"Weapon": 1, "Helmet": 1, "Armor": 1, "Boots": 1, "Ring": 2}
## How rare an item can be, and the color of its name.
@export var rarities := {
	"Common": Color("#d9d4e3"),
	"Uncommon": Color("#8fd07a"),
	"Rare": Color("#5cb8e8"),
	"Legendary": Color("#f0a04b"),
}
## Kinds of damage and their colors. What has no kind counts as Physical.
@export var damage_kinds := {
	"Physical": Color("#ffffff"),
	"Fire": Color("#ff8a3c"),
	"Ice": Color("#7fd4ff"),
	"Poison": Color("#9be05a"),
	"Lightning": Color("#ffe45c"),
}
## How often each item in the bag has been improved.
@export var gear_levels := {}
## Items that were found with properties of their own: "iron_sword#1" -> [[name, value, action, amount]]
@export var rolled := {}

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

@export_group("Player")
@export var coins := 0
@export var health := 6
@export var max_health := 6
## Pixels per second.
@export var walk_speed := 190.0
## Seconds without damage after being hit.
@export var safe_after_hit := 0.9
## Taken off every hit; at least 1 damage is always left.
@export var armor := 0
## Chance that a hit does nothing (0.2 = one in five).
@export_range(0.0, 1.0, 0.05) var block_chance := 0.0

@export_group("Sword")
@export var sword_damage := 2
## Pixels from the middle of the player.
@export var sword_reach := 62.0
## Width of the swing, in degrees.
@export var sword_angle := 120.0
## Seconds a swing takes, and the wait before the next one.
@export var sword_time := 0.14
@export var sword_rest := 0.22
## How far an enemy is pushed back, in pixels.
@export var sword_push := 34.0
## Chance of a critical hit, and how many times stronger it is.
@export_range(0.0, 1.0, 0.05) var critical_chance := 0.0
@export var critical_times := 2.0

@export_group("Dodge")
@export var dodge_distance := 125.0
@export var dodge_time := 0.24
@export var dodge_rest := 0.5

@export_group("Dungeon")
@export var spike_damage := 1
## Seconds the spikes are down and up.
@export var spikes_down := 1.4
@export var spikes_up := 0.8
## Arrows that come out of walls; pixels per second.
@export var arrow_damage := 1
@export var arrow_speed := 300.0
## Health a heart gives back.
@export var heart_health := 2
## Chance that a broken pot holds a heart or a coin.
@export_range(0.0, 1.0, 0.05) var pot_heart_chance := 0.2
@export_range(0.0, 1.0, 0.05) var pot_coin_chance := 0.5
## Light of the dungeon. White: no darkness.
@export var darkness := Color(0.62, 0.6, 0.74)

## Paid for the army every day. Computed by the game, do not set it.
var army_upkeep := 0
