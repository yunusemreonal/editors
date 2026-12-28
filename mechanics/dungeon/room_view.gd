extends Node2D
## The floor and walls of one room. It is dark until the player comes in.

const Light := preload("dungeon_light.gd")

var number := 0
var seen := false
## Enemies of this room that are still alive.
var enemies: Array[Node] = []
## Enemies that come later (DungeonThing).
var waiting: Array[DungeonThing] = []
var switches: Array[Node] = []
var portals: Array[Node2D] = []
## Cells that have turned into something else: cell of the room -> key of DungeonLists.CELLS.
var now := {}
## Cells that are about to give way.
var shakes := {}
## Chests, torches... they appear together with the room.
var things: Array[Node2D] = []
var look: DungeonLook
## Its enemies are dead and its reward was given.
var is_cleared := false

var _room: DungeonRoom
var _open: Array[Vector2i]
var _dungeon: Dungeon
## Kinds of traps in this room that rest in between, and which of them are up.
var _timed: Array[String] = []
var _works := {}


func set_up(dungeon: Dungeon, room: DungeonRoom, open: Array[Vector2i]) -> void:
	_dungeon = dungeon
	_room = room
	_open = open
	look = DungeonLook.of(dungeon.def, room)
	# Always behind everything that stands on it.
	z_index = -10
	modulate = Color(1, 1, 1, 0)
	find_traps()
	for cell in room.cells():
		var rules := DungeonLists.cell(room.cell(cell))
		# One light for every other cell is enough for a lake.
		if rules["light"] > 0.0 and ((cell.x + cell.y) % 2 == 0 or not DungeonRoom.WAYS.any(func(way: Vector2i) -> bool: return room.cell(cell + way) == room.cell(cell))):
			var light := Light.of(rules, look)
			light.position = Dungeon.middle(cell)
			add_child(light)


func find_traps() -> void:
	_timed.clear()
	for key: String in _room.legend.values() + now.values():
		if DungeonLists.cell(key)["picture_up"] and not _timed.has(key):
			_timed.append(key)


func _draw() -> void:
	DungeonPainter.draw_room(self, _room, Vector2.ZERO, DungeonRoom.CELL, _open, _dungeon.def, now, _works, shakes)


func _physics_process(_delta: float) -> void:
	var again := not shakes.is_empty()
	for key in _timed:
		var up := _dungeon.is_working(DungeonLists.cell(key))
		if up != _works.has(key):
			again = true
			if up:
				_works[key] = true
			else:
				_works.erase(key)
	if again:
		queue_redraw()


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
