@tool
extends Control
## A small picture of a room, for lists. The colors are those of DungeonLists.CELLS.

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
	var colors := {}
	var all := what.legend
	for sign: String in all:
		colors[sign] = DungeonLists.cell(all[sign])["map"]
	for y in what.rows.size():
		var row := what.rows[y]
		for x in row.length():
			if colors.has(row[x]):
				on.draw_rect(Rect2(at + Vector2(x, y) * cell, Vector2(cell, cell)).grow(0.2), colors[row[x]])
	for door in what.doors:
		on.draw_rect(Rect2(at + Vector2(door) * cell, Vector2(cell, cell)), Color("#f2d27a"))
