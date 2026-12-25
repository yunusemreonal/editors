extends StaticBody2D
## A wall that the sword breaks. The room draws it; this is only what is in the way.

var _dungeon: Dungeon
var _view: Node2D
## Its cell in the room and in the dungeon.
var _cell := Vector2i.ZERO
var _place := Vector2i.ZERO


func set_up(dungeon: Dungeon, view: Node2D, cell: Vector2i, place: Vector2i) -> void:
	_dungeon = dungeon
	_view = view
	_cell = cell
	_place = place
	position = Dungeon.middle(place)
	collision_layer = Dungeon.WALLS
	add_to_group("breakable")
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(DungeonRoom.CELL, DungeonRoom.CELL)
	shape.shape = box
	add_child(shape)
	dungeon.set_shut([place], true)


## Hit by the sword.
func break_it() -> void:
	if is_queued_for_deletion() or not _view.seen:
		return
	_dungeon.set_shut([_place], false)
	_view.broken[_cell] = true
	_view.queue_redraw()
	Sounds.play("wall_breaks")
	queue_free()
