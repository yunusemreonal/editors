extends Node2D
## A plate in the floor. Whoever steps on it opens the gates of its color.

const SIDE := Vector2(DungeonRoom.CELL, DungeonRoom.CELL)

var thing: DungeonThing
var is_down := false

var _dungeon: Dungeon
## Seconds until it comes up again.
var _left := 0.0
var _drawn_down := false


func set_up(dungeon: Dungeon, what: DungeonThing, _room: int) -> void:
	_dungeon = dungeon
	thing = what
	z_index = -8


func _physics_process(delta: float) -> void:
	var hero := _dungeon.player()
	var pressed := visible and hero != null and hero.global_position.distance_to(global_position) < 24.0
	if pressed:
		_left = thing.seconds
	else:
		_left -= delta
	# Without a time it stays down.
	var down := pressed or (is_down and (thing.seconds <= 0.0 or _left > 0.0))
	if down != is_down:
		is_down = down
		Sounds.play("switch")
	if is_down != _drawn_down or thing.seconds > 0.0:
		_drawn_down = is_down
		queue_redraw()


func _draw() -> void:
	var color := DungeonThing.CIRCUIT_COLORS[thing.circuit]
	draw_texture_rect(DungeonPainter.SWITCH_DOWN if is_down else DungeonPainter.SWITCH, Rect2(-SIDE / 2.0, SIDE), false, color)
	if is_down and thing.seconds > 0.0:
		# How long the gate stays open.
		draw_arc(Vector2.ZERO, 11.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(_left / thing.seconds, 0.0, 1.0), 32, Color.WHITE, 4.0, true)
