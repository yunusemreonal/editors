@tool
extends Control
## A small picture of a room, for lists.

const COLORS := {
	DungeonRoom.CRACKED: Color("#7d7494"),
	DungeonRoom.WALL: Color("#4c4560"),
	DungeonRoom.FLOOR: Color("#a49cb8"),
	DungeonRoom.SPIKES: Color("#c9785d"),
	DungeonRoom.PIT: Color("#17131f"),
}

var room: DungeonRoom


func _init(of: DungeonRoom = null, side := 40.0) -> void:
	room = of
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if room == null or room.size().x == 0:
		return
	var cell := minf(size.x / room.size().x, size.y / room.size().y)
	paint(self, room, (size - Vector2(room.size()) * cell) / 2.0, cell)


static func paint(on: CanvasItem, what: DungeonRoom, at: Vector2, cell: float) -> void:
	for y in what.rows.size():
		for x in what.rows[y].length():
			var kind := what.rows[y][x]
			if COLORS.has(kind):
				on.draw_rect(Rect2(at + Vector2(x, y) * cell, Vector2(cell, cell)).grow(0.2), COLORS[kind])
	for door in what.doors:
		on.draw_rect(Rect2(at + Vector2(door) * cell, Vector2(cell, cell)), Color("#f2d27a"))
