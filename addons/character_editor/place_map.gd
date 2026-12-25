@tool
extends Control
## A picture of a scene with its places and who is where. Click a place to choose it.

signal place_picked(key: String)

const PlaceList = preload("place_list.gd")
const VILLAGERS := "res://mechanics/characters/villagers.gd"

var file := ""
## Key -> where in the scene
var places := {}
var unit := 1.0
## Place of the selected stop.
var chosen := ""
## Places the character goes to, in order.
var route: Array[String] = []
var route_color := Color.WHITE
## [{place, picture, name, inside, main}]
var people: Array[Dictionary] = []

var _screen: SubViewport
var _scene: Node
var _area := Rect2(0, 0, 1152, 648)
var _over := ""


func _init() -> void:
	clip_contents = true
	_screen = SubViewport.new()
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_screen.disable_3d = true
	add_child(_screen)
	resized.connect(_render)
	visibility_changed.connect(_render)


func show_scene(new_file: String) -> void:
	if _scene:
		_scene.queue_free()
		_scene = null
	file = new_file
	places = {}
	if file and ResourceLoader.exists(file):
		_scene = (load(file) as PackedScene).instantiate()
		places = PlaceList.in_scene(_scene, file)
		# Only what the player would see: no windows, no shapes, no signs of the places.
		for type in ["CanvasLayer", "CollisionShape2D", "CollisionPolygon2D", "Marker2D"]:
			for node in _scene.find_children("*", type, true, false):
				node.visible = false
		var villagers := _scene.find_children("*", "Node2D", true, false).filter(func(node: Node) -> bool: return node.get_script() and node.get_script().resource_path == VILLAGERS)
		_area = villagers[0].area if villagers else Rect2(0, 0, ProjectSettings.get_setting("display/window/size/viewport_width", 1152), ProjectSettings.get_setting("display/window/size/viewport_height", 648))
		_screen.add_child(_scene)
	_render()


func _fit() -> Transform2D:
	var zoom := minf(size.x / _area.size.x, size.y / _area.size.y)
	return Transform2D(0.0, Vector2(zoom, zoom), 0.0, (size - _area.size * zoom) / 2.0 - _area.position * zoom)


## The scene does not move here; one picture is enough.
func _render() -> void:
	if not is_visible_in_tree() or size.x < 8.0 or size.y < 8.0:
		return
	_screen.size = size
	_screen.canvas_transform = _fit()
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	if is_inside_tree():
		await get_tree().process_frame
		await get_tree().process_frame
		queue_redraw()


func _draw() -> void:
	if _scene == null:
		return
	draw_texture_rect(_screen.get_texture(), Rect2(Vector2.ZERO, size), false)
	var to_view := _fit()
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.85)
	var line := PackedVector2Array()
	for key in route:
		if places.has(key):
			line.append(to_view * places[key])
	if line.size() > 1:
		draw_polyline(line, Color(0, 0, 0, 0.5), 4.0 * unit, true)
		draw_polyline(line, route_color, 2.0 * unit, true)
	for key: String in places:
		var at: Vector2 = to_view * places[key]
		var big := key == chosen or key == _over
		draw_circle(at, (8.0 if big else 6.0) * unit, Color("#2b2130"))
		draw_circle(at, (6.0 if big else 4.5) * unit, Color.WHITE if key == chosen else Color("#f2d27a"))
		_words(font, letters, at + Vector2(0, 20 * unit), key.get_file().capitalize(), Color.WHITE if big else Color("#f2d27a"))
	var standing := {}
	for person in people:
		if not places.has(person["place"]):
			continue
		# Those at the same place stand next to each other.
		var before: int = standing.get(person["place"], 0)
		standing[person["place"]] = before + 1
		var at: Vector2 = to_view * places[person["place"]] + Vector2(before * 26.0 * unit, -4.0 * unit)
		var picture: Texture2D = person["picture"]
		var tall := (54.0 if person["main"] else 44.0) * unit
		var faded := Color(1, 1, 1, 0.45 if person["inside"] else 1.0)
		if picture:
			var side := picture.get_size() * tall / picture.get_height()
			draw_texture_rect(picture, Rect2(at - Vector2(side.x / 2.0, side.y), side), false, faded)
		_words(font, letters, at - Vector2(0, tall + 4.0 * unit), person["name"], faded)


func _words(font: Font, letters: int, at: Vector2, text: String, color: Color) -> void:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	at.x = clampf(at.x - wide / 2.0, 2.0, maxf(size.x - wide - 2.0, 2.0))
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(5 * unit), Color("#2b2130"))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


func _place_at(at: Vector2) -> String:
	var to_view := _fit()
	var found := ""
	var best := 26.0 * unit
	for key: String in places:
		var far := at.distance_to(to_view * places[key])
		if far < best:
			best = far
			found = key
	return found


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var now := _place_at(event.position)
		if now != _over:
			_over = now
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if now else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var key := _place_at(event.position)
		if key:
			accept_event()
			place_picked.emit(key)
