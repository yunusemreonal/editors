@tool
class_name EnemyPhase
extends Resource
## From a certain health on the enemy is different: faster, angrier, with other attacks.

@export var name := "Furious"
## It begins when this share of the health is left.
@export_range(0.05, 0.95, 0.05) var below := 0.5
## × speed, × damage, × speed of its attacks, × damage it takes.
@export_range(0.0, 5.0, 0.05) var speed := 1.2
@export_range(0.0, 5.0, 0.05) var damage := 1.0
@export_range(0.1, 5.0, 0.05) var tempo := 1.25
@export_range(0.0, 5.0, 0.05) var takes := 1.0
## Seconds in which it stands still and nothing can hurt it.
@export_range(0.0, 10.0, 0.1, "or_greater") var change_time := 1.0
## Shown to the player.
@export var text := ""
@export var picture: Texture2D
@export var sound: AudioStream
## FightPower; they happen once, when it begins. Their "when" does not matter.
@export var begins: Array[Resource] = []
