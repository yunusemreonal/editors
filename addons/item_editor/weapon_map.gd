@tool
extends Control
## All weapons on one sheet: how much damage they do in a second against their price, reach or speed. Whoever stands
## alone at the top left is too good for its price. Dragging a weapon up or down makes it stronger or weaker,
## dragging it sideways (on the sheet with prices) changes its price.

signal picked(key: String)
## Before the first change of a drag.
signal move_started
signal strength_changed(to: float)
signal price_changed(to: int)
signal move_ended

const LINE := Color(1, 1, 1, 0.08)
const INK := Color(1, 1, 1, 0.6)
const FAIR := Color("#7fc4f0")
## Pixels before a drag starts; each direction on its own, so that nothing changes by accident.
const START := 6.0
const ACROSS := {"price": "Price", "reach": "Reach (px)", "seconds": "Seconds for a strike", "hit": "Damage of a hit"}

## [{key, name, icon, color, far, strength, price, reach, seconds, hit}]
var points: Array[Dictionary] = []
var across := "price"
var chosen := ""
var unit := 1.0

var _over := ""
var _dragged := ""
var _from := Vector2.ZERO
var _grab := Vector2.ZERO
var _goes_up := false
var _goes_side := false
var _most := Vector2.ZERO


func _init() -> void:
	clip_contents = true


func point(key: String) -> Dictionary:
	for one in points:
		if one["key"] == key:
			return one
	return {}


# --- Places -------------------------------------------------------------------


func _box() -> Rect2:
	return Rect2(Vector2(44, 12) * unit, size - Vector2(62, 52) * unit)


## The largest numbers of the sheet; they stay while something is dragged.
func most() -> Vector2:
	if _dragged and _most != Vector2.ZERO:
		return _most
	var result := Vector2(1, 1)
	for one in points:
		result = result.max(Vector2(one[across], one["strength"]))
	return result * Vector2(1.0 if across == "price" else 1.12, 1.18)


## Prices grow by times, not by steps: 5, 50 and 500 are equally far from each other.
func _low_price() -> float:
	var low := INF
	for one in points:
		if one["price"] > 0:
			low = minf(low, one["price"])
	return maxf(low * 0.7, 1.0) if low < INF else 1.0


func x_of(value: float) -> float:
	var box := _box()
	if across != "price":
		return box.position.x + value / most().x * box.size.x
	var low := log(_low_price())
	return box.position.x + clampf((log(maxf(value, 0.01)) - low) / (log(most().x * 1.5) - low), 0.0, 1.0) * box.size.x


func y_of(strength: float) -> float:
	var box := _box()
	return box.end.y - strength / most().y * box.size.y


func place_of(one: Dictionary) -> Vector2:
	return Vector2(x_of(one[across]), y_of(one["strength"]))


func _price_at(x: float) -> int:
	var box := _box()
	var low := log(_low_price())
	var price := exp(low + clampf((x - box.position.x) / box.size.x, 0.0, 1.0) * (log(most().x * 1.5) - low))
	return maxi(roundi(snappedf(price, 1.0 if price < 20.0 else 5.0 if price < 200.0 else 10.0)), 1)


func _strength_at(y: float) -> float:
	var box := _box()
	return maxf(snappedf((box.end.y - y) / box.size.y * most().y, 0.1), 0.5)


# --- What is fair -------------------------------------------------------------


## Damage that weapons of this price usually do: [a, b] of a + b * log(price); [] with too few weapons.
## Weapons that shoot count double, as they are safer; far = the line for them.
func fair_line() -> PackedFloat32Array:
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	for one in points:
		if one["price"] > 0:
			xs.append(log(one["price"]))
			ys.append(one["strength"] / (0.5 if one["far"] else 1.0))
	if xs.size() < 3:
		return PackedFloat32Array()
	var middle := Vector2.ZERO
	for i in xs.size():
		middle += Vector2(xs[i], ys[i]) / xs.size()
	var up := 0.0
	var down := 0.0
	for i in xs.size():
		up += (xs[i] - middle.x) * (ys[i] - middle.y)
		down += (xs[i] - middle.x) * (xs[i] - middle.x)
	if down < 0.001:
		return PackedFloat32Array()
	var slope := up / down
	return PackedFloat32Array([middle.y - slope * middle.x, slope])


## How strong it is for its price: 1 = as usual, 1.5 = half as much again.
func worth(one: Dictionary) -> float:
	var line := fair_line()
	if line.is_empty() or one["price"] <= 0:
		return 1.0
	var usual := (line[0] + line[1] * log(one["price"])) * (0.5 if one["far"] else 1.0)
	return one["strength"] / maxf(usual, 0.1)


## The ones that stand out, in words.
func words() -> String:
	var strong := PackedStringArray()
	var weak := PackedStringArray()
	for one in points:
		var is_worth := worth(one)
		if is_worth > 1.3:
			strong.append(one["name"])
		elif is_worth < 0.7:
			weak.append(one["name"])
	var parts := PackedStringArray()
	if strong:
		parts.append("Strong for the price: %s." % ", ".join(strong))
	if weak:
		parts.append("Weak for the price: %s." % ", ".join(weak))
	return " ".join(parts) if parts else "Every weapon is about as strong as its price."


# --- Drawing ------------------------------------------------------------------


func _draw() -> void:
	var box := _box()
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	draw_rect(box, Color(0, 0, 0, 0.25))
	var step := _step(most().y)
	var at := 0.0
	while at <= most().y:
		draw_line(Vector2(box.position.x, y_of(at)), Vector2(box.end.x, y_of(at)), LINE, 1.0)
		draw_string(font, Vector2(0, y_of(at) + letters * 0.35), _short(at), HORIZONTAL_ALIGNMENT_RIGHT, box.position.x - 6 * unit, letters, INK)
		at += step
	var marks := _marks_across()
	for value: float in marks:
		draw_line(Vector2(x_of(value), box.position.y), Vector2(x_of(value), box.end.y), LINE, 1.0)
		draw_string(font, Vector2(x_of(value) - 30 * unit, box.end.y + 4 * unit + font.get_ascent(letters)), _short(value), HORIZONTAL_ALIGNMENT_CENTER, 60 * unit, letters, INK)
	draw_string(font, Vector2(box.position.x, size.y - 5 * unit), ACROSS[across], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, letters, INK)
	draw_string(font, box.position + Vector2(6 * unit, 2 * unit + font.get_ascent(letters)), "Damage per second", HORIZONTAL_ALIGNMENT_LEFT, -1, letters, INK)
	if across == "price":
		_draw_fair(box, font, letters)
	var taken: Array[Rect2] = []
	var side := 28.0 * unit
	for one in points:
		taken.append(Rect2(place_of(one) - Vector2(side, side) * 0.4, Vector2(side, side) * 0.8))
	for one in points:
		var place := place_of(one)
		var is_told: bool = one["key"] == chosen or one["key"] == _over
		draw_circle(place, side * 0.62, Color("#1f1b26"))
		draw_arc(place, side * 0.62, 0, TAU, 32, Color.WHITE if is_told else Color(one["color"], 0.8), (2.5 if is_told else 1.5) * unit, true)
		if one["icon"]:
			draw_texture_rect(one["icon"], Rect2(place - Vector2(side, side) / 2.0, Vector2(side, side)), false)
		else:
			draw_circle(place, side * 0.25, one["color"])
	# Names where there is room for them; the chosen one always has its own.
	var order := points.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["key"] == _over or a["key"] == chosen and b["key"] != _over)
	for one: Dictionary in order:
		var place := place_of(one)
		var is_told: bool = one["key"] == chosen or one["key"] == _over
		var text: String = one["name"]
		if one["key"] == _over or one["key"] == _dragged:
			text += "  %s, %d coins" % [_short(snappedf(one["strength"], 0.1)), one["price"]]
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		var x := clampf(place.x - wide / 2.0, box.position.x + 2 * unit, maxf(box.end.x - wide - 2 * unit, box.position.x))
		var spot := Rect2(x, place.y + side * 0.66, wide, font.get_height(letters))
		if spot.end.y > box.end.y:
			spot.position.y = place.y - side * 0.7 - spot.size.y
		if not is_told and taken.any(func(other: Rect2) -> bool: return other.intersects(spot)):
			continue
		taken.append(spot)
		draw_string_outline(font, spot.position + Vector2(0, font.get_ascent(letters)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(5 * unit), Color("#1f1b26"))
		draw_string(font, spot.position + Vector2(0, font.get_ascent(letters)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color.WHITE if is_told else Color(1, 1, 1, 0.75))


func _draw_fair(box: Rect2, font: Font, letters: int) -> void:
	var line := fair_line()
	if line.is_empty():
		return
	var has_far := points.any(func(one: Dictionary) -> bool: return one["far"])
	for share: float in [1.0, 0.5] if has_far else [1.0]:
		var dots := PackedVector2Array()
		for i in 41:
			var price := exp(lerpf(log(_low_price()), log(most().x * 1.5), i / 40.0))
			var usual := (line[0] + line[1] * log(price)) * share
			if usual >= 0.0 and usual <= most().y:
				dots.append(Vector2(x_of(price), y_of(usual)))
		if dots.size() < 2:
			continue
		if share == 1.0:
			draw_polyline(dots, Color(FAIR, 0.6), 2 * unit, true)
		else:
			for i in range(0, dots.size() - 1, 2):
				draw_line(dots[i], dots[i + 1], Color(FAIR, 0.6), 2 * unit, true)
		var text := "usual" if share == 1.0 else "usual, shooting"
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		draw_string(font, Vector2(minf(dots[-1].x, box.end.x) - wide - 4 * unit, dots[-1].y - 6 * unit), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, FAIR)


func _marks_across() -> Array:
	if across != "price":
		var step := _step(most().x)
		return range(floori(most().x / step) + 1).map(func(i: int) -> float: return i * step)
	return [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 100000.0].filter(func(value: float) -> bool: return value >= _low_price() and value <= most().x * 1.5)


## 1, 2 or 5 of something, so that there are about six lines.
static func _step(whole: float) -> float:
	var rough := whole / 6.0
	var ten := pow(10.0, floorf(log(maxf(rough, 0.0001)) / log(10.0)))
	for one: float in [1.0, 2.0, 5.0]:
		if rough <= one * ten:
			return one * ten
	return 10.0 * ten


static func _short(value: float) -> String:
	return ValueList.short(snappedf(value, 0.01))


# --- Mouse --------------------------------------------------------------------


func _at(place: Vector2) -> String:
	var best := 18.0 * unit
	var found := ""
	for one in points:
		var far := place_of(one).distance_to(place)
		if far < best:
			best = far
			found = one["key"]
	return found


func _get_tooltip(place: Vector2) -> String:
	var one := point(_at(place))
	if one.is_empty():
		return ""
	var parts := PackedStringArray([one["name"], "%s damage per second, %s a hit" % [_short(snappedf(one["strength"], 0.1)), _short(snappedf(one["hit"], 0.1))], "Every %.2f s, reaches %d px" % [one["seconds"], roundi(one["reach"])], "%d coins" % one["price"]])
	var is_worth := worth(one)
	if one["price"] > 0 and absf(is_worth - 1.0) > 0.1:
		parts.append("%d%% %s than usual for its price" % [roundi(absf(is_worth - 1.0) * 100.0), "stronger" if is_worth > 1.0 else "weaker"])
	return "\n".join(parts)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			var found := _at(event.position)
			if found:
				_most = most()
				_dragged = found
				_from = event.position
				_grab = place_of(point(found)) - event.position
				_goes_up = false
				_goes_side = false
				picked.emit(found)
		elif _dragged:
			var was_moved := _goes_up or _goes_side
			_dragged = ""
			if was_moved:
				move_ended.emit()
		queue_redraw()
	elif event is InputEventMouseMotion:
		if _dragged:
			_drag(event.position)
		else:
			var found := _at(event.position)
			if found != _over:
				_over = found
				queue_redraw()
			mouse_default_cursor_shape = Control.CURSOR_MOVE if found and across == "price" else Control.CURSOR_VSIZE if found else Control.CURSOR_ARROW


func _drag(to: Vector2) -> void:
	var was_moved := _goes_up or _goes_side
	_goes_up = _goes_up or absf(to.y - _from.y) > START * unit
	_goes_side = _goes_side or across == "price" and absf(to.x - _from.x) > START * unit
	if not was_moved and (_goes_up or _goes_side):
		move_started.emit()
	if _goes_up:
		strength_changed.emit(_strength_at(to.y + _grab.y))
	if _goes_side:
		price_changed.emit(_price_at(to.x + _grab.x))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _over:
		_over = ""
		queue_redraw()
