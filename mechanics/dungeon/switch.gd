extends Node2D
## A plate in the floor or a lever. It opens the gates of its color.

const Light := preload("dungeon_light.gd")

var thing: DungeonThing
var is_down := false

var _dungeon: Dungeon
var _rules := {}
## Seconds until it comes up again.
var _left := 0.0
var _was_pressed := false


func set_up(dungeon: Dungeon, what: DungeonThing, room: int) -> void:
	_dungeon = dungeon
	thing = what
	_rules = thing.rules()
	if _rules["flat"]:
		z_index = -8
	if _rules["press"] == "strike":
		add_to_group("breakable")
	var light := Light.of(_rules, dungeon.look_of(room))
	if light:
		add_child(light)


func _physics_process(delta: float) -> void:
	var pressed: bool = visible and _rules["press"] != "strike" and _is_somebody_on_it()
	if pressed and not _was_pressed and _rules["toggles"] and is_down:
		_was_pressed = true
		_set_down(false)
		return
	if _rules["toggles"]:
		if pressed and not _was_pressed:
			_set_down(true)
		_was_pressed = pressed
		return
	if pressed:
		_left = thing.seconds
	else:
		_left -= delta
	# Without a time it stays down.
	_set_down(pressed or (is_down and (thing.seconds <= 0.0 or _left > 0.0)))
	if is_down and thing.seconds > 0.0:
		queue_redraw()


func _is_somebody_on_it() -> bool:
	var hero := _dungeon.player()
	if hero and hero.global_position.distance_to(global_position) < _rules["near"]:
		return true
	return _rules["press"] == "anybody" and get_tree().get_nodes_in_group("enemies").any(func(enemy: Node2D) -> bool: return enemy.visible and enemy.global_position.distance_to(global_position) < _rules["near"])


func _set_down(down: bool) -> void:
	if down == is_down:
		return
	is_down = down
	Sounds.play(_rules["sound"])
	queue_redraw()


## Hit by the weapon.
func break_it(by := "weapon") -> void:
	if not visible or by != "weapon" or _rules["press"] != "strike":
		return
	# One swing touches it for several frames.
	if Time.get_ticks_msec() < get_meta("again", 0):
		return
	set_meta("again", Time.get_ticks_msec() + 400)
	_left = thing.seconds
	_set_down(not is_down if _rules["toggles"] else true)


func _draw() -> void:
	DungeonPainter.draw_kind(self, thing, Vector2.ZERO, DungeonRoom.CELL, false, Vector2i.ZERO, is_down)
	if is_down and thing.seconds > 0.0 and not _rules["toggles"]:
		# How long the gate stays open.
		draw_arc(Vector2.ZERO, 11.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(_left / thing.seconds, 0.0, 1.0), 32, Color.WHITE, 4.0, true)
