extends "res://addons/ui_kit/scripts/store.gd"
## All values of the game. Reachable from any code as "Game": Game.money += 50
## To change them, open the game/values.tscn scene and select the "Game" node; they are all in the Inspector.

## Values a unit can cost (and that a top bar could show).
const TOP_BAR := ["money", "workers"]

## Name and icon shown on screen. A value not listed here is shown with its own name.
const LOOKS := {
}

## The player's name; texts show it with {player_name}.
@export var player_name := "Robin"
@export var money := 100
## People who can work or join the army.
@export var workers := 3000

@export_group("Research")
## Days of research done per day (1 = as written in the technology).
@export_range(0.0, 10.0, 0.05, "or_greater") var research_speed := 1.0
## Technologies that can be researched at the same time.
@export_range(1, 10, 1, "or_greater") var research_places := 1
## Technologies that can wait in the queue (0 = no limit).
@export_range(0, 50, 1, "or_greater") var research_queue := 0
## The work done so far is kept when research is stopped.
@export var research_keeps_work := true
## Size of a box in the Research window, and the gap between boxes.
@export var research_box := Vector2(100, 30)
@export var research_gap := Vector2(18, 10)

@export_group("Army")
## Units that can be trained at the same time.
@export var training_places := 2
## Orders that can be given, with those being trained (0 = as many as you like).
@export_range(0, 1000, 1) var training_orders := 0
## An upgrade costs this part of what the new level costs more (1 = all of it).
@export_range(0.0, 5.0, 0.05) var army_upgrade_share := 1.0
## Size of the unit list in the Army window, and width of the card next to it.
@export var army_list_size := Vector2(134, 208)
@export var army_card_width := 330.0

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

@export_group("Sound")
## Sounds that can be heard at the same time. Channels can have a limit of their own.
@export_range(1, 64, 1) var sounds_at_once := 16
## The same sound does not start twice within this many seconds.
@export_range(0.0, 1.0, 0.01) var sound_gap := 0.03
## Seconds for one piece of music to fade into the next.
@export_range(0.0, 20.0, 0.1) var music_fade := 1.5

@export_group("Bag")
## What the player carries: item -> how many. Items are files in res://items/.
@export var bag := {}
## Items the player wears; they are in the bag too.
@export var worn := []
## Places to wear something besides the usual ones: {"Ring": 1} is one more ring. The places themselves, and how rare
## items can be, are in Items > Definitions.
@export var more_places := {}
## How often each item in the bag has been improved.
@export var gear_levels := {}
## Items that were found with properties of their own: "iron_sword#1" -> [[name, value, action, amount]]
@export var rolled := {}
## Keys that open the bag, and the one that uses the first potion.
@export var bag_keys := "I, Tab"
@export var bag_quick_key := "Q"
## How many items stand side by side, and how large each one is, in pixels.
@export var bag_columns := 6
@export var bag_slot_size := 60
## Numbers that get better or worse.
@export var bag_better_color := Color("#2f7a34")
@export var bag_worse_color := Color("#b3372b")
## Powers and charged moves.
@export var bag_power_color := Color("#3d4f9a")

@export_group("Time")
@export var day := 1
## 13.5 = half past one.
@export_range(0.0, 24.0, 0.25) var hour := 8.0
## Minutes of the game that pass in a second.
@export_range(0.0, 60.0, 0.5) var minutes_per_second := 4.0
## Hour of the morning after sleeping.
@export_range(0.0, 24.0, 0.25) var wakes_up_at := 6.0
## The clock on the screen jumps by this many minutes.
@export_range(1, 60, 1) var clock_step := 10
@export var raining := false

@export_group("Friendship")
## The levels (Stranger, Friend...) are in Characters > Definitions.
@export var friendship_max := 100
## For the first conversation of a day.
@export var friendship_for_talking := 2
@export var gifts_per_day := 1
@export var gift_loved := 15
@export var gift_liked := 8
@export var gift_neutral := 2
@export var gift_disliked := -8
## A gift on somebody's birthday counts this many times.
@export_range(1.0, 20.0, 0.5) var gift_birthday := 4.0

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

@export_group("Fights")
## How far touching an enemy pushes the player, in pixels.
@export var touch_push := 30.0
## Places on the floor that keep hurting do so every ... seconds.
@export var floor_hurts_every := 0.5
## Attacks of an enemy that follow each other at once: at most this many.
@export var attack_chain := 8
## Powers that set off other powers: at most this many in a row.
@export var power_chain := 3
## How much farther an enemy sees once it is after the player.
@export var sight_when_chasing := 1.4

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
