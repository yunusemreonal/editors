@tool
extends Control
## The health of an enemy from full to empty, cut into its phases. Drag an edge to let a phase begin earlier or later.

signal picked(number: int)
signal move_started
signal below_changed(number: int, to: float)
signal move_ended

const COLORS := [Color("#5b86b8"), Color("#c9973d"), Color("#c65046"), Color("#8f4bb0"), Color("#3f8f6a")]

var def: EnemyDef
var chosen := 0
var unit := 1.0

var _dragged := -1


## Share of the health with which a phase begins; 0 is the start.
func begins(number: int) -> float:
	return 1.0 if number == 0 else def.phases[number - 1].below


func color_of(number: int) -> Color:
	var own: Color = def.phases[number - 1].color if number else Color(0, 0, 0, 0)
	return own if own.a > 0.0 else COLORS[number % COLORS.size()]


func x_of(share: float) -> float:
	return (1.0 - share) * size.x


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.3))
	if def == null:
		return
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.9)
	for number in def.phases.size() + 1:
		var from := x_of(begins(number))
		var to := x_of(begins(number + 1)) if number < def.phases.size() else size.x
		var box := Rect2(from, 0, to - from, size.y).grow_individual(-0.5, 0, -0.5, 0)
		if box.size.x <= 0.0:
			continue
		draw_rect(box, color_of(number).darkened(0.0 if number == chosen else 0.35))
		var phase: EnemyPhase = def.phases[number - 1] if number else null
		var lines := [phase.name if phase else "Start", "%d health" % roundi(def.most_health() * begins(number))]
		if phase:
			lines.append("speed ×%s  tempo ×%s  damage ×%s" % [ValueList.short(phase.speed), ValueList.short(phase.tempo), ValueList.short(phase.damage)])
		for i in lines.size():
			draw_string(font, Vector2(from + 6 * unit, 4 * unit + font.get_ascent(letters) + i * font.get_height(letters)), lines[i], HORIZONTAL_ALIGNMENT_LEFT, maxf(box.size.x - 8 * unit, 1.0), letters, Color.WHITE if i == 0 else Color(1, 1, 1, 0.8))
		if number == chosen:
			draw_rect(box, Color.WHITE, false, 2.0 * unit)


func _edge_at(at: Vector2) -> int:
	if def:
		for number in range(def.phases.size(), 0, -1):
			if absf(x_of(begins(number)) - at.x) < 6.0 * unit:
				return number
	return -1


func _gui_input(event: InputEvent) -> void:
	if def == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_dragged = _edge_at(event.position)
			if _dragged > 0:
				move_started.emit()
				return
			for number in range(def.phases.size(), -1, -1):
				if event.position.x >= x_of(begins(number)):
					picked.emit(number)
					return
		elif _dragged > 0:
			_dragged = -1
			move_ended.emit()
	elif event is InputEventMouseMotion:
		if _dragged > 0:
			# Between its neighbors.
			var least := begins(_dragged + 1) + 0.05 if _dragged < def.phases.size() else 0.05
			below_changed.emit(_dragged, clampf(snappedf(1.0 - event.position.x / size.x, 0.05), least, maxf(begins(_dragged - 1) - 0.05, least)))
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if _dragged > 0 or _edge_at(event.position) > 0 else Control.CURSOR_ARROW
	queue_redraw()
