extends StaticBody2D
## Bars. They open when all switches of their color are down, or when all enemies of the room are dead.

const SIDE := Vector2(DungeonRoom.CELL, DungeonRoom.CELL)

const Light := preload("dungeon_light.gd")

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
	var light := Light.of(thing.rules(), dungeon.look_of(room))
	if light:
		add_child(light)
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
	Sounds.play(thing.rules()["sound"])
	queue_redraw()


func _draw() -> void:
	if _is_open and thing.rules()["picture_done"] == null:
		# Only the upper end of it looks out of the floor.
		var picture := thing.picture if thing.picture else DungeonPainter.picture_of(thing.kind)
		var part := Vector2(picture.get_width(), picture.get_height() * 7.0 / SIDE.y)
		draw_texture_rect_region(picture, Rect2(-SIDE / 2.0, Vector2(SIDE.x, 7)), Rect2(Vector2.ZERO, part), Color(DungeonLists.circuit_color(thing.circuit) * thing.rules()["color"] * thing.color, 0.7))
	else:
		DungeonPainter.draw_kind(self, thing, Vector2.ZERO, SIDE.x, false, Vector2i.ZERO, _is_open)
