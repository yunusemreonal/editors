@tool
extends Control
## Shows an attack from above, again and again, together with the player. The white dots can be dragged:
## how far, how wide, and from which distance it starts.

signal move_started
signal shape_changed(key: String, to: float)
signal move_ended

const HERO := preload("res://mechanics/hero/hero.svg")
const Shot := preload("res://mechanics/enemies/shot.gd")
const BLUE := Color("#7fc4f0")

var def: EnemyDef
var attack: EnemyAttack
var now := 0.0
var unit := 1.0

var _dragged := ""
var _over := ""
var _zoom := 1.0


func _init() -> void:
	clip_contents = true


## Size of a pixel of the game.
func zoom() -> float:
	if _dragged or attack == null:
		return _zoom
	var far := maxf(attack.to_distance, def.tall)
	if attack.kind == EnemyAttack.Kind.SHOT:
		# Shots go far; what happens near the enemy matters more.
		far = minf(far, maxf(260.0, def.tall))
	else:
		far = maxf(far, attack.farthest(def.body) + def.body)
	_zoom = clampf(minf(size.x, size.y) * 0.46 / maxf(far, 30.0), 0.1, 3.0 * unit)
	return _zoom


## Name -> where it is.
func handles() -> Dictionary[String, Vector2]:
	var result: Dictionary[String, Vector2] = {}
	if attack == null:
		return result
	var middle := size / 2.0
	result["to_distance"] = middle + Vector2(0, attack.to_distance) * zoom()
	if attack.from_distance > 0.0:
		result["from_distance"] = middle + Vector2(0, attack.from_distance) * zoom()
	if attack.kind != EnemyAttack.Kind.SHOT:
		result["reach"] = middle + Vector2(attack.reach, 0) * zoom()
	if attack.kind == EnemyAttack.Kind.SWING:
		result["angle"] = middle + Vector2.from_angle(-deg_to_rad(attack.angle) / 2.0) * attack.reach * zoom()
	elif attack.kind == EnemyAttack.Kind.SHOT and attack.shots > 1 and attack.angle < 360.0:
		result["angle"] = middle + Vector2.from_angle(-deg_to_rad(attack.angle) / 2.0) * 90.0 * zoom()
	return result


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3d3849"))
	if attack == null or def == null:
		return
	var big := zoom()
	var middle := size / 2.0
	var cell := DungeonRoom.CELL * big
	for i in range(-12, 13):
		draw_line(Vector2(middle.x + i * cell, 0), Vector2(middle.x + i * cell, size.y), Color(1, 1, 1, 0.05))
		draw_line(Vector2(0, middle.y + i * cell), Vector2(size.x, middle.y + i * cell), Color(1, 1, 1, 0.05))
	# The attack starts when the player is between these two circles.
	draw_arc(middle, attack.to_distance * big, 0, TAU, 72, Color(BLUE, 0.7), 1.5 * unit, true)
	if attack.from_distance > 0.0:
		draw_arc(middle, attack.from_distance * big, 0, TAU, 72, Color(BLUE, 0.45), 1.5 * unit, true)
	var hit_from := attack.ready_time
	var hit_to := hit_from + attack.hit_time
	var hits := now >= hit_from and now < hit_to
	var ready := clampf(now / maxf(attack.ready_time, 0.01), 0.0, 1.0) if now < hit_from else 0.0
	var at := middle
	if attack.kind == EnemyAttack.Kind.DASH:
		at += Vector2(attack.reach * clampf((now - hit_from) / maxf(attack.hit_time, 0.01), 0.0, 1.0), 0) * big
	if now < hit_to:
		AttackPainter.draw(self, attack, at, Vector2.RIGHT, def.body, ready, hits, big)
	else:
		AttackPainter.draw(self, attack, middle, Vector2.RIGHT, def.body, 0.0, false, big)
	var stands := middle + Vector2(minf(attack.to_distance, attack.farthest(def.body) + 6.0) * 0.86, 0) * big
	DungeonPainter.draw_figure(self, HERO, stands + Vector2(0, 14) * big, 32.0 * big, Color(1, 1, 1, 0.85), true)
	var picture := def.picture
	if now < hit_from and attack.ready_picture:
		picture = attack.ready_picture
	elif hits and attack.hit_picture:
		picture = attack.hit_picture
	if picture:
		DungeonPainter.draw_figure(self, picture, at + Vector2(0, def.body * 0.8) * big, def.tall * big, Color(1.6, 1.6, 1.6) if hits else Color.WHITE)
	draw_arc(at, def.body * big, 0, TAU, 32, Color(1, 1, 1, 0.4), 1.0 * unit, true)
	if attack.kind == EnemyAttack.Kind.SHOT and now >= hit_from:
		var gone := (now - hit_from) * attack.shot_speed + def.body
		if gone < attack.reach:
			for way in attack.shot_ways(Vector2.RIGHT):
				draw_set_transform(middle + way * gone * big, way.angle())
				Shot.draw_shot(self, attack, Vector2.ZERO, big)
				draw_set_transform(Vector2.ZERO)
	var dots := handles()
	for key in dots:
		var wide := (7.0 if key == _over or key == _dragged else 5.0) * unit
		draw_circle(dots[key], wide + 1.5 * unit, Color("#2b2130"))
		draw_circle(dots[key], wide, BLUE if key.ends_with("distance") else Color.WHITE)
	var told := _dragged if _dragged else _over
	if told and dots.has(told):
		var words: String = {"reach": "Reaches %d", "angle": "%d degrees wide", "to_distance": "Starts closer than %d", "from_distance": "Starts farther than %d"}[told] % roundi(attack.get(told))
		var font := get_theme_default_font()
		var letters := get_theme_default_font_size()
		var place := dots[told] + Vector2(12, -8) * unit
		place.x = minf(place.x, size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x - 4)
		draw_string_outline(font, place, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(6 * unit), Color("#2b2130"))
		draw_string(font, place, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


func _handle_at(at: Vector2) -> String:
	var dots := handles()
	var best := 12.0 * unit
	var found := ""
	for key in dots:
		if dots[key].distance_to(at) < best:
			best = dots[key].distance_to(at)
			found = key
	return found


func _gui_input(event: InputEvent) -> void:
	if attack == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_dragged = _handle_at(event.position)
			if _dragged:
				move_started.emit()
		elif _dragged:
			_dragged = ""
			move_ended.emit()
	elif event is InputEventMouseMotion:
		if _dragged:
			var way: Vector2 = event.position - size / 2.0
			if _dragged == "angle":
				shape_changed.emit("angle", clampf(snappedf(rad_to_deg(absf(way.angle())) * 2.0, 5.0), 5.0, 355.0))
			else:
				shape_changed.emit(_dragged, clampf(snappedf(way.length() / zoom(), 5.0), 0.0 if _dragged == "from_distance" else 10.0, 2000.0))
		else:
			_over = _handle_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over or _dragged else Control.CURSOR_ARROW
	queue_redraw()
