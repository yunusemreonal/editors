@tool
class_name ProvinceMiniMap
extends Control
## A small copy of the map. Clicking or dragging moves the camera there.
## View, theme and fog of war change together with the main map.

## Clicked place (map pixels). If there is no camera, move the view with this yourself.
signal point_picked(point: Vector2)

@export var view: ProvinceMapView
## If left empty, the active camera of the screen is used.
@export var camera: Camera2D
@export var background := Color(0.06, 0.07, 0.08, 0.9)

## The area the map is seen in, if it is not the whole screen.
var window: Control

var _picture := Node2D.new()
var _frame := Control.new()
var _last_view := Rect2()


func _ready() -> void:
	# Do not run while the scene is edited.
	if Engine.is_editor_hint() and owner != null:
		set_process(false)
		return
	clip_contents = true
	_picture.draw.connect(_draw_picture)
	add_child(_picture)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	resized.connect(_layout)
	if view:
		view.texture_changed.connect(_layout)
		_layout()


func _layout() -> void:
	if view == null or view.map == null or view.map.size.x == 0:
		return
	_picture.material = view.material
	var zoom := minf(size.x / view.map.size.x, size.y / view.map.size.y)
	_picture.scale = Vector2.ONE * zoom
	_picture.position = (size - Vector2(view.map.size) * zoom) * 0.5
	_picture.queue_redraw()
	_frame.queue_redraw()


func _process(_delta: float) -> void:
	if view and view.map and visible_area() != _last_view:
		_last_view = visible_area()
		_frame.queue_redraw()


## Part of the map visible on the main screen right now.
func visible_area() -> Rect2:
	var inverse := view.get_global_transform_with_canvas().affine_inverse()
	return inverse * (window.get_global_rect() if window else view.get_viewport_rect())


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if not pressed and not dragged:
		return
	accept_event()
	var target := camera if camera else view.get_viewport().get_camera_2d()
	if view.map:
		var point: Vector2 = ((event.position - _picture.position) / _picture.scale.x).clamp(Vector2.ZERO, view.map.size)
		if target:
			target.global_position = view.to_global(point)
		point_picked.emit(point)


func _draw() -> void:
	if not is_processing():
		return
	draw_rect(Rect2(Vector2.ZERO, size), background)


func _draw_picture() -> void:
	if view and view.id_texture():
		_picture.draw_texture_rect(view.id_texture(), Rect2(Vector2.ZERO, view.map.size), false)


func _draw_frame() -> void:
	var area := Rect2(_picture.position + _last_view.position * _picture.scale.x, _last_view.size * _picture.scale.x)
	_frame.draw_rect(area.intersection(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)), Color.WHITE, false, 1.5)
	_frame.draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.7, 0.55), false, 2.0)
