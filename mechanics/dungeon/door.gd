extends StaticBody2D
## Two doors that meet: locked with a key, hidden behind a cracked wall, or shut during a fight.

const DOOR := preload("pictures/door.svg")
const GATE := preload("pictures/gate.svg")
const LOCK := preload("pictures/lock.svg")
const CELL := DungeonRoom.CELL

var lock := 0

var _dungeon: Dungeon
var _joint: Dictionary
var _cells: Array[Vector2i] = []
var _shape := CollisionShape2D.new()
var _is_shut := false
## 1: the first room is known, 2: the second, 3: both.
var _known := 0


func set_up(dungeon: Dungeon, joint: Dictionary) -> void:
	_dungeon = dungeon
	_joint = joint
	lock = joint["lock"]
	_cells = [dungeon.plan.places[joint["a"]].at + joint["door_a"], dungeon.plan.places[joint["b"]].at + joint["door_b"]]
	position = (Dungeon.middle(_cells[0]) + Dungeon.middle(_cells[1])) / 2.0
	collision_layer = Dungeon.WALLS
	z_index = -5
	var box := RectangleShape2D.new()
	box.size = Vector2((_cells[1] - _cells[0]).abs() + Vector2i.ONE) * CELL
	_shape.shape = box
	_shape.disabled = lock == 0
	add_child(_shape)
	if lock:
		dungeon.set_shut(_cells, true)
	if lock == DungeonPlace.HIDDEN:
		add_to_group("breakable")


func belongs_to(room: int) -> bool:
	return _joint["a"] == room or _joint["b"] == room


func shut() -> void:
	if _is_shut or lock:
		return
	_is_shut = true
	_dungeon.set_shut(_cells, true)
	_shape.set_deferred("disabled", false)
	Sounds.play("doors_shut")
	queue_redraw()


## Hit by the sword; only a hidden door breaks.
func break_it() -> void:
	if lock != DungeonPlace.HIDDEN or _known == 0:
		return
	lock = 0
	remove_from_group("breakable")
	_open_now()
	Sounds.play("wall_breaks")


func open_after_fight() -> void:
	if _is_shut:
		_is_shut = false
		_open_now()


func _open_now() -> void:
	_dungeon.set_shut(_cells, false)
	_shape.set_deferred("disabled", true)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	# The half in a room the player has not seen yet stays dark.
	var known := int(_dungeon.is_known(_joint["a"])) + int(_dungeon.is_known(_joint["b"])) * 2
	if known != _known:
		_known = known
		queue_redraw()
	if lock == 0 or not _dungeon.keys.has(lock):
		return
	var hero := _dungeon.player()
	if hero and hero.global_position.distance_to(global_position) < CELL * 1.6:
		lock = 0
		_open_now()
		Sounds.play("doors_open")


func _draw() -> void:
	if (lock == 0 and not _is_shut) or _known == 0:
		return
	if lock == DungeonPlace.HIDDEN:
		for i in 2:
			if _known & (i + 1):
				var box := Rect2(Dungeon.middle(_cells[i]) - position - Vector2(CELL, CELL) / 2.0, Vector2(CELL, CELL))
				DungeonPainter.draw_wall(self, box, _cells[1 - i].y < _cells[i].y, _dungeon.def)
				draw_texture_rect(DungeonPainter.CRACK, box, false)
		return
	for i in 2:
		if _known & (i + 1):
			draw_texture_rect(DOOR if lock else GATE, Rect2(Dungeon.middle(_cells[i]) - position - Vector2(CELL, CELL) / 2.0, Vector2(CELL, CELL)), false)
	if lock:
		var at := Vector2.ZERO if _known == 3 else Dungeon.middle(_cells[_known - 1]) - position
		draw_texture_rect(LOCK, Rect2(at - Vector2(17, 17), Vector2(34, 34)), false, DungeonPlace.KEY_COLORS[lock])
