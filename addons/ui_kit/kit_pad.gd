@tool
## Pixel by pixel drawing board. Left click paints, right click erases. On frames, pink lines show where the corners end.
extends Control

const PALETTE := [
	"#1a1c2c", "#5d275d", "#b13e53", "#ef7d57", "#ffcd75", "#a7f070", "#38b764", "#257179",
	"#29366f", "#3b5dc9", "#41a6f6", "#73eff7", "#f4f4f4", "#94b0c2", "#566c86", "#333c57",
	"#000000", "#ffffff", "#6e2727", "#8b5a2b", "#c28a4f", "#e8c170", "#4a4a4a", "#b8b8b8",
]
const TOOLS := {"pen": "Pen", "erase": "Eraser", "fill": "Bucket", "pick": "Picker", "line": "Line", "rect": "Rectangle"}
const CUT_LINE := Color("#ff4fa3")
const KNOB := 7.0

## The picture changed; previews should refresh.
signal changed
signal color_picked(color: Color)

var image: Image
var color := Color("#f4f4f4")
var tool := "pen"
var mirror_x := false
var mirror_y := false
## Width of the corners on a frame [left, top, right, bottom]; not used for icons.
var cut := [0, 0, 0, 0]
var frame := false
var unit := 1.0

var _undo: Array[Image] = []
var _redo: Array[Image] = []
var _texture: ImageTexture
var _cell := 16.0
var _origin := Vector2.ZERO
var _button := 0
var _start := Vector2i(-1, -1)
var _last := Vector2i(-1, -1)
var _hover := Vector2i(-1, -1)
var _before: Image
var _knob := -1


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	resized.connect(_place)
	start(16, 16)


## A new empty picture or a copy of the given one.
func start(width: int, height: int, from: Image = null) -> void:
	image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	if from:
		var copy := from.duplicate()
		if copy.is_compressed():
			copy.decompress()
		copy.convert(Image.FORMAT_RGBA8)
		image.blit_rect(copy, Rect2i(Vector2i.ZERO, copy.get_size()), Vector2i.ZERO)
	_undo.clear()
	_redo.clear()
	_texture = null
	_fix_cut()
	_refresh()


## The size changes, the drawing stays.
func resize_to(width: int, height: int) -> void:
	_remember()
	var old := image
	image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i.ZERO)
	_texture = null
	_fix_cut()
	_refresh()


func clear() -> void:
	_remember()
	image.fill(Color(0, 0, 0, 0))
	_refresh()


func undo() -> void:
	if _undo:
		_redo.append(image.duplicate())
		image = _undo.pop_back()
		_texture = null
		_fix_cut()
		_refresh()


func redo() -> void:
	if _redo:
		_undo.append(image.duplicate())
		image = _redo.pop_back()
		_texture = null
		_fix_cut()
		_refresh()


## Flips or shifts the picture: "flip_x", "flip_y", "left", "right", "up", "down".
func shift(way: String) -> void:
	_remember()
	match way:
		"flip_x":
			image.flip_x()
		"flip_y":
			image.flip_y()
		_:
			var step: Vector2i = {"left": Vector2i(-1, 0), "right": Vector2i(1, 0), "up": Vector2i(0, -1), "down": Vector2i(0, 1)}[way]
			var old := image.duplicate()
			image.fill(Color(0, 0, 0, 0))
			image.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), step)
	_refresh()


func _remember() -> void:
	_undo.append(image.duplicate())
	if _undo.size() > 80:
		_undo.pop_front()
	_redo.clear()


func _fix_cut() -> void:
	var limit := [image.get_width(), image.get_height(), image.get_width(), image.get_height()]
	for i in 4:
		cut[i] = clampi(cut[i], 0, maxi(limit[i] / 2 - (0 if limit[i] % 2 else 1), 0))


func _refresh() -> void:
	if _texture == null or Vector2i(_texture.get_size()) != image.get_size():
		_texture = ImageTexture.create_from_image(image)
	else:
		_texture.update(image)
	_place()
	changed.emit()


func _place() -> void:
	if image == null:
		return
	var room := size - Vector2(40, 40) * unit
	_cell = maxf(2.0, floorf(minf(room.x / image.get_width(), room.y / image.get_height())))
	_origin = ((size - Vector2(image.get_size()) * _cell) * 0.5).floor()
	queue_redraw()


func cell_at(point: Vector2) -> Vector2i:
	var at := ((point - _origin) / _cell).floor()
	return Vector2i(at)


func _inside(spot: Vector2i) -> bool:
	return spot.x >= 0 and spot.y >= 0 and spot.x < image.get_width() and spot.y < image.get_height()


# --- Painting -----------------------------------------------------------------


## With mirroring on, the opposite sides are painted too.
func _put(spot: Vector2i, paint: Color) -> void:
	var w := image.get_width() - 1
	var h := image.get_height() - 1
	var spots := [spot]
	if mirror_x:
		spots.append(Vector2i(w - spot.x, spot.y))
	if mirror_y:
		spots.append(Vector2i(spot.x, h - spot.y))
	if mirror_x and mirror_y:
		spots.append(Vector2i(w - spot.x, h - spot.y))
	for at: Vector2i in spots:
		if _inside(at):
			image.set_pixelv(at, paint)


func _line(from: Vector2i, to: Vector2i, paint: Color) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i in steps + 1:
		var t := 0.0 if steps == 0 else float(i) / steps
		_put(Vector2i(Vector2(from).lerp(Vector2(to), t).round()), paint)


func _box(from: Vector2i, to: Vector2i, paint: Color) -> void:
	var a := from.min(to)
	var b := from.max(to)
	_line(a, Vector2i(b.x, a.y), paint)
	_line(Vector2i(b.x, a.y), b, paint)
	_line(b, Vector2i(a.x, b.y), paint)
	_line(Vector2i(a.x, b.y), a, paint)


## Paints the connected pixels of the same color.
func fill(spot: Vector2i, paint: Color) -> void:
	if not _inside(spot):
		return
	var spots := [spot]
	if mirror_x:
		spots.append(Vector2i(image.get_width() - 1 - spot.x, spot.y))
	if mirror_y:
		spots.append(Vector2i(spot.x, image.get_height() - 1 - spot.y))
	for begin: Vector2i in spots:
		var old := image.get_pixelv(begin)
		if old.is_equal_approx(paint):
			continue
		var stack: Array[Vector2i] = [begin]
		while stack:
			var at: Vector2i = stack.pop_back()
			if not _inside(at) or not image.get_pixelv(at).is_equal_approx(old):
				continue
			image.set_pixelv(at, paint)
			stack.append_array([at + Vector2i.LEFT, at + Vector2i.RIGHT, at + Vector2i.UP, at + Vector2i.DOWN])


# --- Mouse --------------------------------------------------------------------


## Handles of the cut lines: outside the picture, at the top and left.
func _knobs() -> Array:
	if not frame:
		return []
	var w := image.get_width()
	var h := image.get_height()
	var top := _origin.y - 14.0 * unit
	var left := _origin.x - 14.0 * unit
	return [
		Vector2(_origin.x + cut[0] * _cell, top), Vector2(left, _origin.y + cut[1] * _cell),
		Vector2(_origin.x + (w - cut[2]) * _cell, top), Vector2(left, _origin.y + (h - cut[3]) * _cell),
	]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			grab_focus()
			var knobs := _knobs()
			for i in knobs.size():
				if knobs[i].distance_to(event.position) <= KNOB * 1.6 * unit:
					_knob = i
					accept_event()
					return
			_press(cell_at(event.position), event.button_index)
		elif not event.pressed and event.button_index == _button:
			_release()
		elif not event.pressed and _knob >= 0:
			_knob = -1
			changed.emit()
		accept_event()
	elif event is InputEventMouseMotion:
		var spot := cell_at(event.position)
		if _knob >= 0:
			_drag_knob(event.position)
		elif _button != 0:
			_drag(spot)
		if spot != _hover:
			_hover = spot
			queue_redraw()
	elif event is InputEventKey and event.pressed:
		var control: bool = event.is_command_or_control_pressed()
		match event.keycode:
			KEY_Z when control and event.shift_pressed:
				redo()
			KEY_Z when control:
				undo()
			KEY_Y when control:
				redo()
			KEY_B, KEY_P:
				tool = "pen"
			KEY_E:
				tool = "erase"
			KEY_G:
				tool = "fill"
			KEY_I:
				tool = "pick"
			KEY_L:
				tool = "line"
			KEY_R:
				tool = "rect"
			_:
				return
		changed.emit()
		accept_event()


func _press(spot: Vector2i, button: int) -> void:
	if not _inside(spot):
		return
	var paint := Color(0, 0, 0, 0) if button == MOUSE_BUTTON_RIGHT or tool == "erase" else color
	if tool == "pick":
		if image.get_pixelv(spot).a > 0.0:
			color = image.get_pixelv(spot)
			color_picked.emit(color)
		return
	_remember()
	if tool == "fill":
		fill(spot, paint)
		_refresh()
		return
	_button = button
	_start = spot
	_last = spot
	_before = image.duplicate()
	_put(spot, paint)
	_refresh()


func _drag(spot: Vector2i) -> void:
	var paint := Color(0, 0, 0, 0) if _button == MOUSE_BUTTON_RIGHT or tool == "erase" else color
	match tool:
		"line", "rect":
			image.copy_from(_before)
			if tool == "line":
				_line(_start, spot, paint)
			else:
				_box(_start, spot, paint)
		_:
			_line(_last, spot, paint)
	_last = spot
	_refresh()


func _release() -> void:
	_button = 0
	_before = null


func _drag_knob(point: Vector2) -> void:
	var w := image.get_width()
	var h := image.get_height()
	match _knob:
		0:
			cut[0] = roundi((point.x - _origin.x) / _cell)
		1:
			cut[1] = roundi((point.y - _origin.y) / _cell)
		2:
			cut[2] = w - roundi((point.x - _origin.x) / _cell)
		3:
			cut[3] = h - roundi((point.y - _origin.y) / _cell)
	_fix_cut()
	queue_redraw()


# --- Drawing ------------------------------------------------------------------


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#191c20"))
	var w := image.get_width()
	var h := image.get_height()
	var whole := Rect2(_origin, Vector2(w, h) * _cell)
	# Transparent areas are shown as a checkerboard.
	var square := maxf(_cell, 8.0)
	var y := 0.0
	while y < whole.size.y:
		var x := 0.0
		while x < whole.size.x:
			var dark := int(x / square + y / square) % 2 == 0
			draw_rect(Rect2(whole.position + Vector2(x, y), Vector2(minf(square, whole.size.x - x), minf(square, whole.size.y - y))), Color("#3a3f47") if dark else Color("#2c3036"))
			x += square
		y += square
	draw_texture_rect(_texture, whole, false)
	if _cell >= 6.0:
		var grid := Color(1, 1, 1, 0.07)
		for i in range(1, w):
			draw_line(whole.position + Vector2(i * _cell, 0), whole.position + Vector2(i * _cell, whole.size.y), grid)
		for i in range(1, h):
			draw_line(whole.position + Vector2(0, i * _cell), whole.position + Vector2(whole.size.x, i * _cell), grid)
	if mirror_x:
		draw_line(whole.position + Vector2(whole.size.x * 0.5, -4), whole.position + Vector2(whole.size.x * 0.5, whole.size.y + 4), Color(0.4, 0.8, 1, 0.5), 1.0)
	if mirror_y:
		draw_line(whole.position + Vector2(-4, whole.size.y * 0.5), whole.position + Vector2(whole.size.x + 4, whole.size.y * 0.5), Color(0.4, 0.8, 1, 0.5), 1.0)
	if frame:
		var knobs := _knobs()
		for i in 4:
			var vertical := i % 2 == 0
			var at: float = knobs[i].x if vertical else knobs[i].y
			var from := Vector2(at, whole.position.y - 6) if vertical else Vector2(whole.position.x - 6, at)
			var to := Vector2(at, whole.end.y + 6) if vertical else Vector2(whole.end.x + 6, at)
			draw_line(from, to, CUT_LINE, 2.0)
			draw_circle(knobs[i], KNOB * unit, CUT_LINE, true, -1.0, true)
	draw_rect(whole.grow(1.0), Color(1, 1, 1, 0.35), false, 1.0)
	if _inside(_hover) and _knob < 0:
		draw_rect(Rect2(whole.position + Vector2(_hover) * _cell, Vector2.ONE * _cell), Color(color, 0.5) if tool not in ["erase", "pick"] else Color(1, 1, 1, 0.3))
		draw_rect(Rect2(whole.position + Vector2(_hover) * _cell, Vector2.ONE * _cell), Color.WHITE, false, 1.0)
