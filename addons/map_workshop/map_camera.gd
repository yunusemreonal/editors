class_name ProvinceMapCamera
extends Camera2D
## Strategy game camera: zooms towards the cursor with the wheel, drags with the middle button, pans when the mouse
## reaches the edge of the screen or with the arrow keys, and never leaves the map. Just give the map to view.

enum Drag { MIDDLE, RIGHT, NONE }

@export var view: ProvinceMapView
@export_group("Zoom")
@export_range(0.1, 40.0) var max_zoom := 12.0
## If 0, zooms out until the map fits the screen.
@export_range(0.0, 10.0) var min_zoom := 0.0
@export_range(1.02, 2.0) var zoom_step := 1.18
## Smoothness of zooming. 0: instant.
@export_range(0.0, 0.5) var smooth_time := 0.1
@export_group("Pan")
@export var drag_button := Drag.MIDDLE
@export var edge_scroll := true
@export_range(1.0, 100.0) var edge_size := 10.0
@export var arrow_keys := true
@export var wasd_keys := false
## Screen pixels per second.
@export_range(50.0, 5000.0) var speed := 900.0
## The camera must not show the outside of the map.
@export var stay_on_map := true
## Touch screen: drag with one finger, zoom with two.
@export var touch := true

var _goal_zoom := 1.0
## The last zoom the camera wrote; tells if zoom was changed from outside.
var _known_zoom := 1.0
var _anchor := Vector2.ZERO
var _dragging := false
var _touches := {}
var _pinch := 0.0
var _mouse_inside := true
var _tween: Tween


func _ready() -> void:
	_goal_zoom = zoom.x
	_known_zoom = zoom.x
	_keep_inside()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_MOUSE_ENTER:
			_mouse_inside = true
		NOTIFICATION_WM_MOUSE_EXIT:
			_mouse_inside = false
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_dragging = false


## Fits the whole map to the screen.
func fit_map() -> void:
	_stop()
	_goal_zoom = lowest_zoom()
	zoom = Vector2.ONE * _goal_zoom
	_known_zoom = zoom.x
	if view and view.map:
		global_position = map_area().get_center()


## Moves smoothly to a point on the map. The zoom does not change if near is 0.
func go_to(point: Vector2, near := 0.0, time := 0.5) -> void:
	_stop()
	_goal_zoom = clampf(near if near > 0.0 else zoom.x, lowest_zoom(), max_zoom)
	var target := view.to_global(point) if view else point
	if time <= 0.0:
		zoom = Vector2.ONE * _goal_zoom
		global_position = target
		_keep_inside()
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "global_position", target, time)
	_tween.tween_property(self, "zoom", Vector2.ONE * _goal_zoom, time)


func go_to_province(id: int, near := 0.0, time := 0.5) -> void:
	if view.map.stats.has(id):
		go_to(view.map.center_of(id), near, time)


## Place of the map in the scene.
func map_area() -> Rect2:
	return view.get_global_transform() * Rect2(Vector2.ZERO, view.map.size)


func lowest_zoom() -> float:
	if min_zoom > 0.0 or view == null or view.map == null:
		return maxf(min_zoom, 0.05)
	var screen := get_viewport_rect().size / map_area().size
	return minf(minf(screen.x, screen.y), max_zoom)


func _stop() -> void:
	if _tween:
		_tween.kill()
		_tween = null
		_known_zoom = zoom.x


func _process(delta: float) -> void:
	if _tween and not _tween.is_running():
		_stop()
	var way := _scroll_way()
	if way != Vector2.ZERO:
		_stop()
		global_position += way * speed * delta / zoom.x
	if _tween == null or not _tween.is_running():
		if zoom.x != _known_zoom and _tween == null:
			_goal_zoom = zoom.x
		_goal_zoom = clampf(_goal_zoom, lowest_zoom(), max_zoom)
		if not is_equal_approx(zoom.x, _goal_zoom):
			var weight := 1.0 if smooth_time <= 0.0 else 1.0 - exp(-delta / smooth_time * 2.0)
			var next := lerpf(zoom.x, _goal_zoom, weight)
			if absf(next / _goal_zoom - 1.0) < 0.002:
				next = _goal_zoom
			# The place under the cursor stays still on screen.
			var offset_now := _anchor - get_viewport_rect().size * 0.5
			global_position += offset_now * (1.0 / zoom.x - 1.0 / next)
			zoom = Vector2.ONE * next
		_known_zoom = zoom.x
	_keep_inside()


func _scroll_way() -> Vector2:
	var way := Vector2.ZERO
	# Arrow keys must not pan the map while typing.
	var writing := get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit
	if not writing:
		for item: Array in [[KEY_LEFT, KEY_A, Vector2.LEFT], [KEY_RIGHT, KEY_D, Vector2.RIGHT], [KEY_UP, KEY_W, Vector2.UP], [KEY_DOWN, KEY_S, Vector2.DOWN]]:
			if (arrow_keys and Input.is_key_pressed(item[0])) or (wasd_keys and Input.is_key_pressed(item[1])):
				way += item[2]
	if edge_scroll and _mouse_inside and not _dragging and get_window().has_focus() and get_viewport().gui_get_hovered_control() == null:
		var mouse := get_viewport().get_mouse_position()
		var screen := get_viewport_rect().size
		if Rect2(Vector2.ZERO, screen).has_point(mouse):
			way.x += float(mouse.x > screen.x - edge_size) - float(mouse.x < edge_size)
			way.y += float(mouse.y > screen.y - edge_size) - float(mouse.y < edge_size)
	return way.limit_length()


func _keep_inside() -> void:
	if not stay_on_map or view == null or view.map == null:
		return
	var area := map_area()
	var half := get_viewport_rect().size * 0.5 / zoom
	for axis in 2:
		if half[axis] * 2.0 >= area.size[axis]:
			global_position[axis] = area.get_center()[axis]
		else:
			global_position[axis] = clampf(global_position[axis], area.position[axis] + half[axis], area.end[axis] - half[axis])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed:
				_zoom_by(zoom_step if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / zoom_step, event.position)
		elif drag_button != Drag.NONE and event.button_index == [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT][drag_button]:
			_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		# The button may have been released outside the window.
		_dragging = event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE if drag_button == Drag.MIDDLE else MOUSE_BUTTON_MASK_RIGHT) != 0
		if _dragging:
			_stop()
			global_position -= event.relative / zoom
	elif event is InputEventMagnifyGesture:
		_zoom_by(event.factor, event.position)
	elif event is InputEventPanGesture:
		_stop()
		global_position += event.delta * 20.0 / zoom
	elif event is InputEventScreenTouch and touch:
		if event.pressed:
			# A touch that starts on the interface (button, window, minimap) must not pan the map.
			if _over_gui(event.position):
				return
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_pinch = 0.0
	elif event is InputEventScreenDrag and touch and _touches.has(event.index):
		_touches[event.index] = event.position
		_stop()
		if _touches.size() == 1:
			# One finger: drag the map.
			global_position -= event.relative / zoom
		elif _touches.size() >= 2:
			# Two fingers: zoom by moving them apart or together.
			var points: Array = _touches.values()
			var gap: float = points[0].distance_to(points[1])
			if _pinch > 0.0 and gap > 0.0:
				_zoom_by(gap / _pinch, (points[0] + points[1]) * 0.5)
			_pinch = gap


func _over_gui(point: Vector2) -> bool:
	var control := get_viewport().gui_get_hovered_control()
	return control != null and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point)


func _zoom_by(factor: float, at: Vector2) -> void:
	_stop()
	_anchor = at
	_goal_zoom = clampf(_goal_zoom * factor, lowest_zoom(), max_zoom)
