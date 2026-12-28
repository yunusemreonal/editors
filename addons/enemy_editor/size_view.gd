@tool
extends Control
## The enemy next to the player, as large as in the game: its picture, the part that can be hit, its shield and light.
## Drag the dots: its height, its half width.

signal move_started
signal size_changed(key: String, to: float)
signal move_ended

const HERO := preload("res://mechanics/hero/hero.svg")

var def: EnemyDef
var unit := 1.0
var _brain: EnemyBrain
var _dragged := ""
var _over := ""
var _zoom := 1.0


func show_def(to: EnemyDef) -> void:
	def = to
	_brain = EnemyBrain.new(def, Vector2.ZERO) if def else null
	queue_redraw()


func _process(_delta: float) -> void:
	# The light and the sign over a sleeping one move.
	if is_visible_in_tree() and def and (MadeLists.value(EnemyLists.RANKS, def.rank, "glow").a > 0.0 or def.idle("sign")):
		queue_redraw()


func zoom() -> float:
	if _dragged == "" and def:
		_zoom = clampf(minf(size.y * 0.8 / maxf(def.high(), 44.0), size.x * 0.62 / maxf(def.high() + 40.0, 80.0)), 0.1, 2.2 * unit)
	return _zoom


func _feet() -> Vector2:
	return Vector2(size.x * 0.6, size.y - 16.0 * unit)


func _handles() -> Dictionary[String, Vector2]:
	var big := zoom()
	return {"tall": _feet() - Vector2(0, def.high() * big), "body": _feet() + Vector2(def.body, -def.body * 0.8) * big}


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3d3849"))
	if def == null:
		return
	var big := zoom()
	var feet := _feet()
	var ground := feet.y
	draw_line(Vector2(0, ground), Vector2(size.x, ground), Color(1, 1, 1, 0.12), unit)
	DungeonPainter.draw_figure(self, HERO, Vector2(size.x * 0.2, ground), 32.0 * big, Color.WHITE)
	var middle := feet - Vector2(0, def.body * 0.8) * big
	FightPainter.aura(self, _brain, feet, big)
	if def.picture:
		DungeonPainter.draw_figure(self, def.picture, feet - Vector2(0, def.lift if def.flies else 0.0) * big, def.high() * big, def.tint)
	draw_arc(middle, def.body * big, 0, TAU, 40, Color(1, 1, 1, 0.5), 1.5 * unit, true)
	if def.shield > 0.0:
		var half := deg_to_rad(minf(def.shield, 359.0)) / 2.0
		draw_arc(middle, (def.body + 7.0) * big, PI - half, PI + half, 40, Color(0.75, 0.85, 1.0, 0.9), 3.5 * big, true)
	var dots := _handles()
	for key in dots:
		var wide := (7.0 if key in [_over, _dragged] else 5.0) * unit
		draw_circle(dots[key], wide + 1.5 * unit, Color("#2b2130"))
		draw_circle(dots[key], wide, Color.WHITE)
	var told := _dragged if _dragged else _over
	if told:
		var font := get_theme_default_font()
		var letters := get_theme_default_font_size()
		var words: String = {"tall": "Height %d px", "body": "Half width %d px"}[told] % roundi(def.get(told))
		var at := Vector2(6 * unit, 4 * unit + font.get_ascent(letters))
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(6 * unit), Color("#2b2130"))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


func _gui_input(event: InputEvent) -> void:
	if def == null:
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
		if _dragged == "tall":
			size_changed.emit("tall", clampf(roundf((_feet().y - event.position.y) / _zoom / def.of_rank("size")), 8.0, 600.0))
		elif _dragged == "body":
			size_changed.emit("body", clampf(roundf((event.position.x - _feet().x) / _zoom), 4.0, 200.0))
		else:
			_over = _handle_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over or _dragged else Control.CURSOR_ARROW
	queue_redraw()


func _handle_at(at: Vector2) -> String:
	var dots := _handles()
	for key in dots:
		if dots[key].distance_to(at) < 12.0 * unit:
			return key
	return ""
