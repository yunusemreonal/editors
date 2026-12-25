extends StaticBody2D
## Bars. They open when all switches of their color are down, or when all enemies of the room are dead.

const SIDE := Vector2(DungeonRoom.CELL, DungeonRoom.CELL)

var thing: DungeonThing

var _dungeon: Dungeon
var _room := -1
var _is_open := false
var _shape := CollisionShape2D.new()


func set_up(dungeon: Dungeon, what: DungeonThing, room: int) -> void:
	_dungeon = dungeon
	thing = what
	_room = room
	collision_layer = Dungeon.WALLS
	z_index = -5
	var box := RectangleShape2D.new()
	box.size = SIDE
	_shape.shape = box
	add_child(_shape)


func _ready() -> void:
	_dungeon.set_shut([Dungeon.cell_of(position)], true)


func _physics_process(_delta: float) -> void:
	var open := _dungeon.is_gate_open(_room, thing.circuit)
	if open == _is_open:
		return
	# It does not close on top of somebody.
	if not open:
		var here: Array[Node] = get_tree().get_nodes_in_group("enemies")
		here.append(_dungeon.player())
		for someone: Node2D in here:
			if someone and someone.global_position.distance_to(global_position) < 44.0:
				return
	_is_open = open
	_dungeon.set_shut([Dungeon.cell_of(position)], not open)
	_shape.set_deferred("disabled", open)
	Sounds.play("gate")
	queue_redraw()


func _draw() -> void:
	if _is_open:
		# Only the ends of the bars look out of the floor.
		draw_texture_rect_region(DungeonPainter.GATE, Rect2(-SIDE / 2.0, Vector2(SIDE.x, 7)), Rect2(0, 0, 96, 14), Color(DungeonThing.CIRCUIT_COLORS[thing.circuit], 0.7))
	else:
		draw_texture_rect(DungeonPainter.GATE, Rect2(-SIDE / 2.0, SIDE), false, DungeonThing.CIRCUIT_COLORS[thing.circuit])
