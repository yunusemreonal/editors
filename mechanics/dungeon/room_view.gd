extends Node2D
## The floor and walls of one room. It is dark until the player comes in.

var number := 0
var seen := false
## Enemies of this room that are still alive.
var enemies: Array[Node] = []
## Enemies that come later (DungeonThing).
var waiting: Array[DungeonThing] = []
var switches: Array[Node] = []
## Cracked walls that are gone.
var broken := {}
## Chests, torches... they appear together with the room.
var things: Array[Node2D] = []

var _room: DungeonRoom
var _open: Array[Vector2i]
var _look: DungeonDef


func set_up(room: DungeonRoom, open: Array[Vector2i], look: DungeonDef) -> void:
	_room = room
	_open = open
	_look = look
	# Always behind everything that stands on it.
	z_index = -10
	modulate = Color(1, 1, 1, 0)


func _draw() -> void:
	DungeonPainter.draw_room(self, _room, Vector2.ZERO, DungeonRoom.CELL, _open, _look, broken)


func show_room() -> void:
	if seen:
		return
	seen = true
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.35)
	for thing in things:
		if is_instance_valid(thing):
			thing.visible = true
			thing.modulate.a = 0.0
			thing.create_tween().tween_property(thing, "modulate:a", 1.0, 0.35)
