@tool
extends Control
## All enemies as dots: to the right the fights last longer, further up they cost the player more health.
## Click one to choose it, drag it to where it should be.

signal picked(key: String)
## Where it was dropped: seconds and health.
signal wanted(key: String, time: float, lost: float)

const GOLD := Color("#f2d27a")

## key -> {def, time, lost, won}
var foes := {}
var chosen := ""
## Health of the player; a line shows it.
var health := 0.0
var unit := 1.0

var _over := ""
var _dragged := ""
var _moved := false
var _at := Vector2.ZERO
var _pressed_at := Vector2.ZERO
var _most := Vector2(10, 5)


func _box() -> Rect2:
	return Rect2(48 * unit, 14 * unit, maxf(size.x - 66 * unit, 10), maxf(size.y - 56 * unit, 10))


func show_foes(to: Dictionary) -> void:
	foes = to
	if _dragged == "":
		_most = Vector2(6, 3)
		for key: String in foes:
			_most.x = maxf(_most.x, foes[key]["time"] * 1.12)
			_most.y = maxf(_most.y, foes[key]["lost"] * 1.15)
	queue_redraw()


## The square root gives those at the lower left more room; a boss is far away from all others.
func place_of(time: float, lost: float) -> Vector2:
	var box := _box()
	return Vector2(box.position.x + sqrt(clampf(time / _most.x, 0.0, 1.0)) * box.size.x, box.end.y - sqrt(clampf(lost / _most.y, 0.0, 1.0)) * box.size.y)


func numbers_at(at: Vector2) -> Vector2:
	var box := _box()
	var part := Vector2((at.x - box.position.x) / box.size.x, (box.end.y - at.y) / box.size.y).clamp(Vector2.ZERO, Vector2.ONE)
	return part * part * _most


static func steps(most: float) -> Array[float]:
	var result: Array[float] = []
	for value: float in [0, 1, 2, 5, 10, 20, 40, 80, 160, 320, 640, 1280]:
		if value <= most:
			result.append(value)
	return result


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
	var box := _box()
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	var dim := Color(1, 1, 1, 0.55)
	for value in steps(_most.x):
		var x := place_of(value, 0).x
		draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), Color(1, 1, 1, 0.07), unit)
		draw_string(font, Vector2(x - 20 * unit, box.end.y + 16 * unit), "%d" % value, HORIZONTAL_ALIGNMENT_CENTER, 40 * unit, letters, dim)
	for value in steps(_most.y):
		var y := place_of(0, value).y
		draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color(1, 1, 1, 0.07), unit)
		draw_string(font, Vector2(box.position.x - 40 * unit, y + letters * 0.35), "%d" % value, HORIZONTAL_ALIGNMENT_RIGHT, 34 * unit, letters, dim)
	draw_string(font, Vector2(box.position.x, box.end.y + 34 * unit), "Seconds a fight takes →", HORIZONTAL_ALIGNMENT_RIGHT, box.size.x, letters, dim)
	draw_set_transform(Vector2(12 * unit, box.position.y), -PI / 2.0)
	draw_string(font, Vector2(-box.size.y, 0), "Health the player loses →", HORIZONTAL_ALIGNMENT_RIGHT, box.size.y, letters, dim)
	draw_set_transform(Vector2.ZERO)
	if health > 0.0 and health <= _most.y:
		var y := place_of(0, health).y
		draw_dashed_line(Vector2(box.position.x, y), Vector2(box.end.x, y), Color("#e0564b", 0.8), 1.5 * unit, 6 * unit)
		draw_string(font, Vector2(box.position.x + 6 * unit, y - 4 * unit), "All the player has", HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color("#ff9a90"))
	var taken: Array[Rect2] = []
	var order := foes.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return b == chosen if a != chosen else false)
	for key: String in order:
		_draw_foe(key)
		var wide := Vector2(_radius(key), _radius(key))
		taken.append(Rect2(_spot(key) - wide, wide * 2.0))
	# The one under the mouse and the chosen one get their names first.
	order.reverse()
	if order.has(_over):
		order.erase(_over)
		order.push_front(_over)
	for key: String in order:
		_draw_name(key, font, letters, taken)
	if _dragged and _moved:
		var to := numbers_at(_at)
		var words := "%.0f s, %.1f health" % [to.x, to.y]
		draw_string_outline(font, _at + Vector2(20, -20) * unit, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(6 * unit), Color("#2b2130"))
		draw_string(font, _at + Vector2(20, -20) * unit, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, GOLD)


func _spot(key: String) -> Vector2:
	return _at if key == _dragged and _moved else place_of(foes[key]["time"], foes[key]["lost"])


func _radius(key: String) -> float:
	return (19.0 if key in [_over, chosen, _dragged] else 16.0) * unit


func _draw_foe(key: String) -> void:
	var def: EnemyDef = foes[key]["def"]
	var at := _spot(key)
	var wide := _radius(key)
	draw_circle(at, wide + 2 * unit, GOLD if key == chosen else Color("#2b2130"))
	draw_circle(at, wide, Color("#4b445c"))
	if def.picture:
		var side := def.picture.get_size() * wide * 1.6 / maxf(def.picture.get_width(), def.picture.get_height())
		draw_texture_rect(def.picture, Rect2(at - side / 2.0, side), false, def.tint)


## The name goes where there is room; in a crowd it shows once the mouse is on the enemy.
func _draw_name(key: String, font: Font, letters: int, taken: Array[Rect2]) -> void:
	var def: EnemyDef = foes[key]["def"]
	var at := _spot(key)
	var wide := _radius(key)
	var must := key in [_over, chosen]
	var long := font.get_string_size(def.name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
	var paper := Rect2(_box().position.x + 2 * unit, 0, size.x - _box().position.x, _box().end.y + 4 * unit)
	var places: Array[Vector2] = [Vector2(wide + 5 * unit, letters * 0.35), Vector2(-wide - 5 * unit - long.x, letters * 0.35), Vector2(-long.x / 2.0, wide + letters + 2 * unit), Vector2(-long.x / 2.0, -wide - 5 * unit)]
	var free := places.filter(func(off: Vector2) -> bool:
		var room := Rect2(at + off - Vector2(0, letters), long)
		return paper.encloses(room) and not taken.any(func(other: Rect2) -> bool: return other.intersects(room)))
	if free.is_empty() and must:
		free = places.filter(func(off: Vector2) -> bool: return Rect2(Vector2.ZERO, size).encloses(Rect2(at + off - Vector2(0, letters), long)))
	if free.is_empty():
		return
	var off: Vector2 = free[0]
	taken.append(Rect2(at + off - Vector2(0, letters), long))
	draw_string_outline(font, at + off, def.name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(5 * unit), Color("#1d1a22"))
	draw_string(font, at + off, def.name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, GOLD if key == chosen else Color.WHITE)


func _foe_at(at: Vector2) -> String:
	var best := 20.0 * unit
	var found := ""
	for key: String in foes:
		var far := place_of(foes[key]["time"], foes[key]["lost"]).distance_to(at)
		if far < best:
			best = far
			found = key
	return found


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_dragged = _foe_at(event.position)
			_pressed_at = event.position
			_at = event.position
			_moved = false
			if _dragged:
				picked.emit(_dragged)
		elif _dragged:
			var key := _dragged
			_dragged = ""
			if _moved:
				var to := numbers_at(event.position)
				wanted.emit(key, maxf(to.x, 1.0), to.y)
	elif event is InputEventMouseMotion:
		if _dragged:
			_moved = _moved or event.position.distance_to(_pressed_at) > 8.0 * unit
			_at = event.position.clamp(_box().position, _box().end)
		else:
			_over = _foe_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over or _dragged else Control.CURSOR_ARROW
	queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	var key := _foe_at(at)
	if key == "":
		return ""
	var foe: Dictionary = foes[key]
	return "%s\nA fight takes %.0f s and costs %.1f health.\nDrag it to where it should be." % [foe["def"].name, foe["time"], foe["lost"]]
