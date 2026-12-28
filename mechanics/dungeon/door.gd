extends StaticBody2D
## Two doors that meet: locked, hidden behind a cracked wall, or shut during a fight.
## What opens a lock and how it looks is in DungeonLists.LOCKS.

const CELL := DungeonRoom.CELL

## Key of DungeonLists.LOCKS; "": open.
var lock := ""

var _dungeon: Dungeon
var _joint: Dictionary
var _rules := {}
var _cells: Array[Vector2i] = []
var _shape := CollisionShape2D.new()
var _is_shut := false
## 1: the first room is known, 2: the second, 3: both.
var _known := 0
var _was_near := false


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
	_shape.disabled = lock == ""
	add_child(_shape)
	if lock:
		_rules = DungeonLists.lock(lock)
		dungeon.set_shut(_cells, true)
		if _rules["opens"] in ["strike", "blast"]:
			add_to_group("breakable")


func belongs_to(room: int) -> bool:
	return _joint["a"] == room or _joint["b"] == room


func shut() -> void:
	if _is_shut or lock:
		return
	_is_shut = true
	_dungeon.set_shut(_cells, true)
	_shape.set_deferred("disabled", false)
	_dungeon.happens("doors_shut")
	queue_redraw()


## Hit by the weapon ("weapon") or by an explosion ("blast").
func break_it(by := "weapon") -> void:
	if lock == "" or _known == 0 or _rules["opens"] != ("blast" if by == "blast" else "strike"):
		return
	remove_from_group("breakable")
	_unlock()


func _unlock() -> void:
	lock = ""
	_open_now()
	Sounds.play(_rules["sound"])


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
	if lock == "" or _rules["opens"] in ["strike", "blast"]:
		return
	if _rules["opens"] == "dead":
		if [_joint["a"], _joint["b"]].any(func(room: int) -> bool: return _dungeon.is_known(room) and not _dungeon.is_fight(room)):
			_unlock()
		return
	var hero := _dungeon.player()
	var near := hero != null and hero.global_position.distance_to(global_position) < CELL * 1.6
	if near and _can_pay():
		_unlock()
	elif near and not _was_near and _rules["says"]:
		_dungeon.message.emit(_rules["says"].replace("%d", str(int(_rules["costs"]))))
	_was_near = near


func _can_pay() -> bool:
	match _rules["opens"]:
		"key":
			if not _dungeon.keys.has(lock):
				return false
			_dungeon.use_key(lock)
		"coins":
			if Game.coins < int(_rules["costs"]):
				return false
			Game.coins -= int(_rules["costs"])
		"value":
			var now: Variant = Gear.value(_rules["value"]) if _rules["value"] else null
			return true if now else false
	return true


func _draw() -> void:
	if (lock == "" and not _is_shut) or _known == 0:
		return
	for i in 2:
		if not _known & (i + 1):
			continue
		var look := _dungeon.look_of(_joint["a"] if i == 0 else _joint["b"])
		var box := Rect2(Dungeon.middle(_cells[i]) - position - Vector2(CELL, CELL) / 2.0, Vector2(CELL, CELL))
		if lock and _rules["looks"] == "wall":
			DungeonPainter.draw_wall(self, box, _cells[1 - i].y < _cells[i].y, look)
			if _rules["picture"]:
				draw_texture_rect(_rules["picture"], box, false)
		elif lock and _rules["looks"] == "picture":
			if _rules["picture"]:
				draw_texture_rect(_rules["picture"], box, false, _rules["color"])
		else:
			var picture := look.door if lock and _rules["looks"] == "door" else look.bars
			if picture:
				draw_texture_rect(picture, box, false, look.door_color)
	if lock and _rules["looks"] in ["door", "bars"] and _rules["picture"]:
		var at := Vector2.ZERO if _known == 3 else Dungeon.middle(_cells[_known - 1]) - position
		draw_texture_rect(_rules["picture"], Rect2(at - Vector2(17, 17), Vector2(34, 34)), false, _rules["color"])
