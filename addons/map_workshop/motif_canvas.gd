@tool
extends Control
## Grid for drawing a pattern. Since the pattern repeats side by side on the map, a drawing that leaves one edge continues from the other.

## A drawing is finished; the pixels changed.
signal drawn(pixels: PackedByteArray)
## The picker took a color.
signal color_picked(color: Color)
signal undo_requested
signal redo_requested

enum Pen { DRAW, ERASE, FILL, PICK }

var image: Image
var pen := Pen.DRAW
var color := Color("#2f5d3a")
var thickness := 1

var _texture: ImageTexture
var _drawing := false
var _erasing := false
var _last := Vector2i.ZERO
var _hover := Vector2i(-1, -1)


func _init() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_exited.connect(func() -> void:
		_hover = Vector2i(-1, -1)
		queue_redraw())


func show_pixels(side: int, pixels: PackedByteArray) -> void:
	image = Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, pixels)
	_texture = ImageTexture.create_from_image(image)
	queue_redraw()


## Shifts the pattern; with the edges in the middle, the seams can be fixed.
func slide(by: Vector2i) -> void:
	var side := image.get_width()
	var moved := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			moved.set_pixel(posmod(x + by.x, side), posmod(y + by.y, side), image.get_pixel(x, y))
	image = moved
	_finish()


func clear() -> void:
	image.fill(Color.TRANSPARENT)
	_finish()


func _area() -> Rect2:
	var side := minf(size.x, size.y)
	return Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side)


func _cell_at(point: Vector2) -> Vector2i:
	var area := _area()
	return Vector2i(((point - area.position) / area.size.x * image.get_width()).floor())


func _gui_input(event: InputEvent) -> void:
	if image == null:
		return
	if event is InputEventKey and event.pressed and event.is_command_or_control_pressed() and event.keycode in [KEY_Z, KEY_Y]:
		accept_event()
		if event.keycode == KEY_Y or event.shift_pressed:
			redo_requested.emit()
		else:
			undo_requested.emit()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		var cell := _cell_at(event.position)
		if not event.pressed:
			if _drawing:
				_drawing = false
				_finish()
			return
		if not _area().has_point(event.position):
			return
		_erasing = pen == Pen.ERASE or event.button_index == MOUSE_BUTTON_RIGHT
		if pen == Pen.PICK and not _erasing:
			var found := image.get_pixelv(cell)
			if found.a > 0.0:
				color_picked.emit(Color(found, 1.0))
		elif pen == Pen.FILL:
			_fill(cell, Color.TRANSPARENT if _erasing else color)
			_finish()
		else:
			_drawing = true
			_last = cell
			_stamp(cell)
	elif event is InputEventMouseMotion:
		var cell := _cell_at(event.position)
		if _drawing and cell != _last:
			var steps := maxi(absi(cell.x - _last.x), absi(cell.y - _last.y))
			for i in range(1, steps + 1):
				_stamp(Vector2i((Vector2(_last).lerp(cell, float(i) / steps)).round()))
			_last = cell
		if cell != _hover:
			_hover = cell
			queue_redraw()


func _stamp(cell: Vector2i) -> void:
	var side := image.get_width()
	for y in thickness:
		for x in thickness:
			var at := cell + Vector2i(x, y) - Vector2i.ONE * ((thickness - 1) / 2)
			image.set_pixel(posmod(at.x, side), posmod(at.y, side), Color.TRANSPARENT if _erasing else color)
	_texture.update(image)
	queue_redraw()


func _fill(start: Vector2i, ink: Color) -> void:
	var side := image.get_width()
	var old := image.get_pixelv(start)
	image.set_pixelv(start, ink)
	# Compare rounded to 8 bits; otherwise a filled place would be filled again.
	if image.get_pixelv(start) == old:
		return
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := Vector2i(posmod(cell.x + way.x, side), posmod(cell.y + way.y, side))
			if image.get_pixelv(next) == old:
				image.set_pixelv(next, ink)
				queue.append(next)


func _finish() -> void:
	_texture.update(image)
	queue_redraw()
	drawn.emit(image.get_data())


func _draw() -> void:
	if image == null:
		return
	var area := _area()
	var side := image.get_width()
	var step := area.size.x / side
	draw_rect(area, Color(0.24, 0.25, 0.27))
	for y in 16:
		for x in 16:
			if (x + y) % 2:
				draw_rect(Rect2(area.position + Vector2(x, y) * area.size / 16.0, area.size / 16.0), Color(0.29, 0.3, 0.32))
	draw_texture_rect(_texture, area, false)
	for i in side + 1:
		var line := Color(1, 1, 1, 0.22 if i % 8 == 0 else 0.08)
		draw_line(area.position + Vector2(i * step, 0), area.position + Vector2(i * step, area.size.y), line)
		draw_line(area.position + Vector2(0, i * step), area.position + Vector2(area.size.x, i * step), line)
	if Rect2i(0, 0, side, side).has_point(_hover):
		var wide := thickness if pen in [Pen.DRAW, Pen.ERASE] else 1
		var from := area.position + Vector2(_hover - Vector2i.ONE * ((wide - 1) / 2)) * step
		draw_rect(Rect2(from, Vector2.ONE * step * wide), Color(1, 1, 1, 0.8), false, 1.5)
