@tool
extends Control
## A whole room as it will look, fitted into its place.

signal clicked

var room: DungeonRoom
var look: DungeonDef
var is_chosen := false

## Pictures nobody holds are gone right after they were drawn.
var _held := {}


func _init() -> void:
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#120e17"))
	if room == null or room.size().x == 0:
		return
	_held = EnemyDef.all()
	var cell := minf(size.x / (room.size().x + 0.5), size.y / (room.size().y + 0.5))
	var at := (size - Vector2(room.size()) * cell) / 2.0
	DungeonPainter.draw_room(self, room, at, cell, room.doors, look)
	for flat: bool in [true, false]:
		for thing: DungeonThing in room.things:
			if thing and (thing.flat or thing.rules()["flat"]) == flat:
				DungeonPainter.draw_thing(self, room, thing, at + (Vector2(thing.at) + Vector2(0.5, 0.5)) * cell, cell)
	for door in room.doors:
		draw_rect(Rect2(at + Vector2(door) * cell, Vector2(cell, cell)), Color("#f2d27a"), false, 2.0)
	if is_chosen:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#f2d27a"), false, 3.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()
