@tool
extends Control
## The area where the map is drawn and the tools work.

signal selection_changed
signal tool_changed
signal committed
signal message(text: String)

enum Tool { SELECT, ASSIGN, BRUSH, ERASE, LASSO, KNIFE, BORDER, RIVER, STRAIT, SITE, LAND, PASTE, TEXT }
enum Protect { NONE, FILLED, WATER, LAND }

const MapData = preload("map_data.gd")
const MapView = preload("map_view.gd")
const Shapes = preload("map_shapes.gd")
const InfoBox = preload("info_box.gd")
const MiniMap = preload("mini_map.gd")
const HISTORY_LIMIT := 60
const LOCK_HINT := "This place is locked. Select it and press L to unlock."
const GOLD := Color("#ffd86b")
const TOOL_HINTS := {
	Tool.SELECT: "Click: select · Shift+click: add to selection · Middle button: pan · Wheel: zoom",
	Tool.ASSIGN: "Choose the target on the right, then drag on the map · Right click: pick the target from the map",
	Tool.BRUSH: "Drag: grow the selected region · Start with Shift: draw a new region · Right click: pick region · [ ]: brush size",
	Tool.ERASE: "Drag: erase from the map · [ ]: brush size",
	Tool.LASSO: "Hold and draw the outline of the shape; it becomes a new region when released",
	Tool.KNIFE: "Draw a line through a region; the region splits along that line",
	Tool.BORDER: "Drag over borders. Choose smooth or jagged on the right · [ ]: brush size",
	Tool.RIVER: "Drag along a region border: add a river. Start on an existing river to delete it",
	Tool.STRAIT: "Drag from a coast across the sea: add a strait. Click a strait: delete",
	Tool.SITE: "Click: place a site · Drag a site: move · Right click: select site · Del: delete selected site",
	Tool.LAND: "Paint: add land, divided into regions when released · Start with Shift: turn to sea · [ ]: brush size",
	Tool.TEXT: "Draw the line the text follows · Drag a text: move · Right click: select · Del: delete",
	Tool.PASTE: "Click: place · Q / E: rotate · X: mirror · Esc: finish",
}
var map: MapData
var view: MapView
var selection: Array[int] = []
var tool := Tool.SELECT
var brush_radius := 12.0
var protect := Protect.NONE
## Target of the ASSIGN tool: a text in terrain mode, a number in state/country mode.
var assign_terrain := ""
## Targets of the ASSIGN tool on the upper layers: layer key -> record number
var assign_groups := {}
## Value to write in the custom field view. null: deletes the value.
var assign_value: Variant = null
## Type used by the SITE tool.
var site_type := ""
var selected_site := 0
var selected_text := 0
var _moving_text := false
## Settings of the continent brush and re-dividing. No upper layer is made if group_size is 0.
var cell_size := 28.0
var group_size := 5
var rough_coast := true
## Piece of map copied with Ctrl+C; it stays when another map is opened.
var clipboard := {}
var paste_angle := 0.0
var paste_flip := false
var paste_over_land := true
var paste_owners := true
## New frame to show while the size window is open.
var frame_preview := Rect2i()
## Place of the background picture on the map.
var reference_rect := Rect2()
## Amount the assign tool writes in the resource view.
var assign_amount := 50.0
## BORDER tool: smooths when off, makes jagged when on.
var roughen := false
var symmetry := MapData.Symmetry.NONE
var reference: Texture2D
var reference_opacity := 0.5
var dirty := false

## The info box of the game; in the editor it also opens for the selected place.
var info_box: InfoBox
var show_info_box := true:
	set(value):
		show_info_box = value
		_show_info()
var mini_map: MiniMap

var _overlay: Control
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _current := {}
var _stroking := false
var _panning := false
var _last := Vector2.ZERO
var _changed := Rect2i()
var _path := PackedVector2Array()
var _paint_id := 0
var _mirror_id := 0
var _stroke_source := PackedInt32Array()
var _river_add := true
var _river_started := false
var _needs_fit := true


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	view = MapView.new()
	view.interactive = false
	view.conquest_time = 0.0
	view.mode = MapView.Mode.TERRAIN
	view.material.set_shader_parameter("show_empty", true)
	add_child(view)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	mini_map = MiniMap.new()
	mini_map.view = view
	mini_map.window = self
	mini_map.point_picked.connect(func(point: Vector2) -> void:
		view.position = size * 0.5 - point * view.scale.x
		_needs_fit = false
		_overlay.queue_redraw())
	add_child(mini_map)
	info_box = InfoBox.new()
	add_child(info_box)
	info_box.watch(view)
	info_box.resized.connect(_overlay.queue_redraw)
	info_box.visibility_changed.connect(_overlay.queue_redraw)
	if Engine.is_editor_hint():
		info_box.ui_scale = EditorInterface.get_editor_scale()
	resized.connect(func() -> void:
		_place_mini_map()
		if _needs_fit:
			fit())
	mouse_exited.connect(_overlay.queue_redraw)


## The minimap is at the bottom right; it moves to the top right if the info box is in that corner.
func _place_mini_map() -> void:
	if map == null:
		return
	var extent := Vector2(map.size) * minf(200.0 / map.size.x, 140.0 / map.size.y) * info_box.ui_scale
	mini_map.size = extent
	var corner_taken: bool = map.info_box.get("corner", 2) == 3
	mini_map.position = Vector2(size.x - extent.x - 12.0, 12.0 if corner_taken else size.y - extent.y - 12.0)


func _show_info() -> void:
	if not show_info_box or tool != Tool.SELECT or selection.size() != 1:
		info_box.close()
	elif info_box.province != selection[0]:
		info_box.show_province(selection[0])


func open(new_map: MapData) -> void:
	_stroking = false
	map = new_map
	info_box.close()
	reference_rect = Rect2(Vector2.ZERO, map.size)
	if map.stats.is_empty():
		map.analyze()
	view.map = map
	_undo.clear()
	_redo.clear()
	_take_snapshot()
	dirty = false
	selected_site = 0
	selected_text = 0
	check_targets()
	select([])
	fit()
	_place_mini_map()
	committed.emit()


## When definitions change, turns assign targets that no longer exist into a valid value.
func check_targets() -> void:
	if not map.terrains.has(assign_terrain):
		assign_terrain = map.default_terrain()
	if not map.site_types.has(site_type):
		site_type = "" if map.site_types.is_empty() else map.site_types.keys()[0]
	if not map.sites.has(selected_site):
		selected_site = 0
	if not map.texts.has(selected_text):
		selected_text = 0
	for kind: String in map.upper_layers():
		if not map.records_of(kind).has(assign_groups.get(kind, 0)):
			assign_groups[kind] = 0
	var key := view.active_field()
	if not key.is_empty() and assign_value != null and map.parse_field(key, str(assign_value)) == null:
		assign_value = _first_value(key)


## Opens the map of a layer.
func show_layer(kind: String) -> void:
	view.layer_key = kind
	set_mode(MapView.mode_of(kind))


## Shows a custom field and gives the assign tool a suitable first value.
func show_field(key: String) -> void:
	view.field_key = key
	assign_value = _first_value(key)


func _first_value(key: String) -> Variant:
	match map.fields[key]["type"]:
		"number":
			return 1
		"flag":
			return true
		"list":
			return null if map.fields[key]["options"].is_empty() else map.fields[key]["options"].keys()[0]
	return null


func fit() -> void:
	if map == null or size.x < 10.0 or size.y < 10.0:
		return
	_needs_fit = true
	var zoom := minf(size.x / map.size.x, size.y / map.size.y) * 0.96
	view.scale = Vector2.ONE * zoom
	view.position = (size - Vector2(map.size) * zoom) * 0.5
	_overlay.queue_redraw()


## Brings the given provinces to the middle of the screen.
func focus_on(ids: Array) -> void:
	var area := Rect2()
	for id: int in ids:
		if map.stats.has(id):
			var part := Rect2(map.stats[id]["rect"])
			area = area.merge(part) if area.has_area() else part
	if not area.has_area():
		return
	var zoom := clampf(minf(size.x / area.size.x, size.y / area.size.y) * 0.45, 0.3, 6.0)
	view.scale = Vector2.ONE * zoom
	view.position = size * 0.5 - area.get_center() * zoom
	_needs_fit = false
	_overlay.queue_redraw()


func set_tool(next: Tool) -> void:
	_cancel_stroke()
	tool = next
	_show_info()
	_overlay.queue_redraw()
	tool_changed.emit()
	message.emit(TOOL_HINTS[tool])


func set_mode(mode: MapView.Mode) -> void:
	view.mode = mode
	if mode == MapView.Mode.FIELD and assign_value == null and view.active_field():
		show_field(view.active_field())
	check_targets()
	select(selection)


func select(ids: Array) -> void:
	selection.clear()
	for id: int in ids:
		if map.provinces.has(id) and id not in selection:
			selection.append(id)
	view.set_selection(_highlighted())
	_show_info()
	selection_changed.emit()


## While a layer is shown, the whole region the selected province belongs to is highlighted.
func _highlighted() -> Array:
	if selection.size() != 1 or map.is_water(selection[0]):
		return selection
	var kind := view._layer_shown()
	var group := map.id_of(kind, selection[0])
	if kind == "province" or group == 0:
		return selection
	return map.provinces.keys().filter(func(id: int) -> bool: return map.id_of(kind, id) == group)

# --- History ------------------------------------------------------------------


func commit(text: String, changed := Rect2i()) -> void:
	if changed.has_area():
		map.analyze(changed)
		map.pixels_changed.emit()
	map.prune()
	_undo.append(_current)
	if _undo.size() > HISTORY_LIMIT:
		_undo.pop_front()
	_redo.clear()
	_take_snapshot()
	dirty = true
	check_targets()
	map.info_changed.emit()
	select(selection.duplicate())
	_place_mini_map()
	committed.emit()
	message.emit(text)


func _take_snapshot() -> void:
	_current = map.snapshot()
	_current["reference_rect"] = reference_rect


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> void:
	_travel(_undo, _redo, "Undone")


func redo() -> void:
	_travel(_redo, _undo, "Redone")


func _travel(from: Array[Dictionary], to: Array[Dictionary], text: String) -> void:
	_cancel_stroke()
	if from.is_empty():
		return
	var step: Dictionary = from.pop_back()
	to.append(_current)
	var resized: bool = step["size"] != map.size
	map.restore(step, _current)
	if resized:
		fit()
	_current = step
	reference_rect = step["reference_rect"]
	dirty = true
	check_targets()
	select(selection.duplicate())
	committed.emit()
	message.emit(text)


func _cancel_stroke() -> void:
	if not _stroking:
		return
	_stroking = false
	_path.clear()
	# Return an unfinished stroke to the last recorded state.
	map.restore(_current, {"pixels": PackedByteArray()})
	select(selection.duplicate())


# --- Actions called from the panel --------------------------------------------


## Is there an unfinished drawing? No backup is made meanwhile.
func is_stroking() -> bool:
	return _stroking


## The selected provinces; if a layer is shown, all provinces of the selected record.
func targets() -> Array:
	return _highlighted().duplicate()


## Warns and returns true if there is a locked province.
func _blocked(ids: Array) -> bool:
	if not ids.any(map.is_locked):
		return false
	message.emit("The selection has a locked place. Unlock it first (L).")
	return true


## Unlocks the selection; locks it if all are unlocked.
func toggle_lock() -> void:
	var ids := targets()
	if ids.is_empty():
		message.emit("Select a place first to lock it.")
		return
	var locking := not ids.all(map.is_locked)
	for id: int in ids:
		if locking:
			map.locked[id] = true
		else:
			map.locked.erase(id)
	commit("%d places locked" % ids.size() if locking else "%d places unlocked" % ids.size())


func unlock_all() -> void:
	map.locked.clear()
	commit("Everything unlocked")


## Changes the frame of the map. area is in current coordinates. Returns a description if there is a problem.
func resize_map(area: Rect2i, with_sea: bool) -> String:
	if area.size.x < 64 or area.size.y < 64 or area.size.x > MapData.MAX_SIZE or area.size.y > MapData.MAX_SIZE:
		return "New size %d × %d. Each side must be between 64 and %d." % [area.size.x, area.size.y, MapData.MAX_SIZE]
	if area == Rect2i(Vector2i.ZERO, map.size):
		return "The size did not change."
	for id: int in map.locked:
		if map.stats.has(id) and not area.encloses(map.stats[id]["rect"]):
			return "There is a locked place in the cropped part: %s. Unlock it first." % map.provinces[id]["name"]
	var added := map.resize(area)
	# A cropped edge may have cut a region there in two.
	var whole := Rect2i(Vector2i.ONE, map.size - Vector2i.ONE * 2)
	Shapes.heal(map, map.stats.keys().filter(func(id: int) -> bool: return not whole.encloses(map.stats[id]["rect"])))
	if with_sea and not added.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = area.size.x * 4096 + area.size.y
		Shapes.fill(map, added, 66.0, map.default_terrain(true), 0, rng)
	reference_rect.position -= Vector2(area.position)
	map.pixels_changed.emit()
	commit("New size: %d × %d" % [area.size.x, area.size.y])
	fit()
	return ""


## Divides the area of the selected provinces again.
func rebuild_selected() -> void:
	var ids := targets()
	if ids.is_empty() or _blocked(ids):
		return
	var whole_group := ids.size() != selection.size()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var created := Shapes.rebuild(map, ids, cell_size, group_size, rng)
	map.pixels_changed.emit()
	selection.assign(created.slice(0, 1) if whole_group else created)
	commit("%d places divided into %d new regions" % [ids.size(), created.size()])


func copy_selected() -> bool:
	var ids := targets()
	if ids.is_empty():
		message.emit("Select a place first to copy it.")
		return false
	clipboard = Shapes.copy(map, ids)
	paste_angle = 0.0
	paste_flip = false
	message.emit("%d regions copied. Paste with Ctrl+V; you can also open another map and paste there." % ids.size())
	return true


## Copies and fills the place with the neighboring sea (or with emptiness if there is none).
func cut_selected() -> void:
	var ids := targets()
	if _blocked(ids) or not copy_selected():
		return
	var seas := {}
	for id: int in ids:
		for other: int in map.neighbors_of(id):
			if map.is_water(other) and other not in ids and not map.locked.has(other):
				seas[other] = seas.get(other, 0) + map.stats[id]["neighbors"][other]
	var sea := 0
	for other: int in seas:
		if seas[other] > seas.get(sea, 0):
			sea = other
	for site: int in map.sites.keys():
		if map.site_province(site) in ids:
			map.sites.erase(site)
	var area := map.replace_ids(ids, sea)
	selection = []
	commit("Cut. Paste with Ctrl+V", area)


func start_paste() -> void:
	if clipboard.is_empty():
		message.emit("Select a place and copy it with Ctrl+C first.")
	else:
		set_tool(Tool.PASTE)


func _place_clipboard(at: Vector2) -> void:
	var created := Shapes.paste(map, clipboard, at, paste_angle, paste_flip, paste_over_land, paste_owners)
	if created.is_empty():
		message.emit("The piece does not fit here: it is locked, outside the map or protected land.")
		return
	map.pixels_changed.emit()
	selection.assign(created)
	commit("%d regions pasted" % created.size())


func merge_selected() -> void:
	if selection.size() < 2 or _blocked(selection):
		return
	var target := selection[0]
	map.merge_amounts(selection)
	var area := map.replace_ids(selection.slice(1), target)
	selection = [target]
	commit("Merged", area)


func subdivide_selected(count: int) -> void:
	if selection.size() != 1 or _blocked(selection):
		return
	var area: Rect2i = map.stats[selection[0]]["rect"]
	var ids := map.subdivide(selection[0], count)
	if ids.is_empty():
		message.emit("This region is too small to be split into %d pieces." % count)
		return
	selection = ids
	map.analyze(area)
	map.share_split(ids)
	commit("Split into %d pieces" % count, area)


func delete_selected() -> void:
	if selection.is_empty() or _blocked(selection):
		return
	var area := map.replace_ids(selection, 0)
	selection = []
	commit("Selection deleted", area)


func make_symmetric() -> void:
	if symmetry == MapData.Symmetry.NONE:
		message.emit("Choose the kind of symmetry first.")
		return
	if not map.locked.is_empty():
		message.emit("The map cannot be made symmetric while it has locked places. Unlock them first.")
		return
	map.symmetrize(symmetry)
	map.pixels_changed.emit()
	commit("The map was made symmetric")


func connect_islands() -> void:
	var added := map.connect_islands()
	if added == 0:
		message.emit("There is no separate land to connect.")
	else:
		commit("%d straits added" % added)


func fill_empty_with_sea() -> void:
	var pixels := map.pixels()
	if pixels.find(0) < 0:
		message.emit("There is no empty area on the map.")
		return
	var id := map.add_province(map.default_terrain(true))
	map.provinces[id]["name"] = map.terrains[map.default_terrain(true)]["name"]
	for i in pixels.size():
		if pixels[i] == 0:
			pixels[i] = id
	map.set_pixels(map.size, pixels)
	commit("Empty areas became sea", Rect2i(Vector2i.ZERO, map.size))


# --- Input --------------------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	if map == null:
		return
	if event is InputEventKey and event.pressed:
		_handle_key(event)
	elif event is InputEventMouseButton:
		_handle_button(event)
	elif event is InputEventPanGesture:
		view.position -= event.delta * 20.0
		_needs_fit = false
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.position, event.factor)
	elif event is InputEventMouseMotion:
		if _panning:
			view.position += event.relative
			_needs_fit = false
		elif _stroking:
			_continue_stroke(_to_map(event.position))
		view.hovered = 0 if _stroking else map.province_at(_to_map(event.position))
		_overlay.queue_redraw()


func _handle_key(event: InputEventKey) -> void:
	var command := event.is_command_or_control_pressed()
	var handled := true
	if command and event.keycode == KEY_Z and event.shift_pressed:
		redo()
	elif command and event.keycode == KEY_Z:
		undo()
	elif command and event.keycode == KEY_Y:
		redo()
	elif command and event.keycode == KEY_C:
		copy_selected()
	elif command and event.keycode == KEY_X:
		cut_selected()
	elif command and event.keycode == KEY_V:
		start_paste()
	elif command or event.alt_pressed:
		handled = false
	elif tool == Tool.PASTE and event.keycode in [KEY_Q, KEY_E, KEY_X]:
		if event.keycode == KEY_X:
			paste_flip = not paste_flip
		else:
			paste_angle = wrapf(paste_angle + deg_to_rad(15.0 if event.keycode == KEY_E else -15.0), -PI, PI)
		_overlay.queue_redraw()
		tool_changed.emit()
	elif event.keycode == KEY_T:
		set_tool(Tool.TEXT)
	elif event.keycode == KEY_DELETE and tool == Tool.TEXT:
		delete_text()
	elif event.keycode == KEY_L:
		toggle_lock()
	elif event.keycode == KEY_K:
		set_tool(Tool.LAND)
	elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
		set_tool((event.keycode - KEY_1) as Tool)
	elif event.keycode == KEY_0:
		set_tool(Tool.SITE)
	elif event.keycode == KEY_BRACKETLEFT or event.physical_keycode == KEY_BRACKETLEFT:
		_resize_brush(0.8)
	elif event.keycode == KEY_BRACKETRIGHT or event.physical_keycode == KEY_BRACKETRIGHT:
		_resize_brush(1.25)
	elif event.keycode == KEY_DELETE and tool == Tool.SITE:
		delete_site()
	elif event.keycode == KEY_DELETE:
		delete_selected()
	elif event.keycode == KEY_M:
		merge_selected()
	elif event.keycode == KEY_F:
		fit()
	elif event.keycode == KEY_ESCAPE:
		if _stroking:
			_cancel_stroke()
		elif tool == Tool.PASTE:
			set_tool(Tool.SELECT)
		else:
			select([])
	else:
		handled = false
	if handled:
		accept_event()


func _resize_brush(factor: float) -> void:
	brush_radius = clampf(brush_radius * factor, 2.0, 120.0)
	_overlay.queue_redraw()
	tool_changed.emit()


func _handle_button(event: InputEventMouseButton) -> void:
	accept_event()
	var point := _to_map(event.position)
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom_at(event.position, 1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
		MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
		MOUSE_BUTTON_RIGHT:
			if event.pressed and not _stroking:
				if tool == Tool.SITE:
					select_site(view.site_at(point))
				elif tool == Tool.TEXT:
					select_text(view.text_at(point))
				else:
					_pick(map.province_at(point))
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab_focus()
				_start_stroke(point, event.shift_pressed)
			elif _stroking:
				_finish_stroke()


func _pick(id: int) -> void:
	if id == 0:
		return
	if tool == Tool.ASSIGN:
		assign_terrain = map.provinces[id]["terrain"]
		for kind: String in map.upper_layers():
			assign_groups[kind] = map.id_of(kind, id)
		assign_amount = map.resource_amount(id, view.active_resource())
		if view.mode == MapView.Mode.FIELD and view.active_field():
			assign_value = map.field_value(view.active_field(), id)
	select([id])


func select_site(site: int) -> void:
	selected_site = site
	if site > 0:
		site_type = map.sites[site]["type"]
	selection_changed.emit()
	_overlay.queue_redraw()


func select_text(id: int) -> void:
	selected_text = id
	selection_changed.emit()
	_overlay.queue_redraw()


func delete_text() -> void:
	if map.texts.erase(selected_text):
		selected_text = 0
		commit("Text deleted")


## Makes a three-point text curve from the drawn path. A short line or a click places straight text.
func _finish_text() -> void:
	if _moving_text:
		if _changed.has_area():
			commit("Text moved")
		return
	var start := _path[0]
	var end := _last
	var middle := _path[_path.size() / 2]
	if start.distance_to(end) * view.scale.x < 30.0:
		var reach := 70.0 / view.scale.x
		middle = start
		end = start + Vector2(reach, 0)
		start -= Vector2(reach, 0)
	else:
		# The exact middle of the path: by length, not by number of points.
		var half := MapView._length_of(_path) * 0.5
		for i in range(1, _path.size()):
			half -= _path[i - 1].distance_to(_path[i])
			if half <= 0.0:
				middle = _path[i]
				break
	# The text must not be upside down.
	if end.x < start.x:
		var swap := start
		start = end
		end = swap
	selected_text = map.add_text("New text", PackedVector2Array([start, middle, end]), clampf(26.0 / view.scale.x, 3.0, 200.0))
	commit("Text added. Change its name and size on the right.")


func delete_site() -> void:
	if map.sites.erase(selected_site):
		selected_site = 0
		commit("Site deleted")


func _start_stroke(point: Vector2, shift: bool) -> void:
	var id := map.province_at(point)
	if tool == Tool.SELECT:
		if not shift:
			select([id])
		elif id in selection:
			select(selection.filter(func(other: int) -> bool: return other != id))
		else:
			select(selection + ([id] as Array[int]))
		return
	if tool == Tool.ASSIGN and view.mode == MapView.Mode.PROVINCE:
		message.emit("For the assign tool choose another view at the top (terrain, resource, data or an upper layer).")
		return
	if tool == Tool.ASSIGN and view.mode == MapView.Mode.RESOURCE and view.active_resource().is_empty():
		message.emit("Add a New resource on the right first.")
		return
	if tool == Tool.ASSIGN and view.mode == MapView.Mode.FIELD and view.active_field().is_empty():
		message.emit("Add a data field in the Definitions window first.")
		return
	if tool == Tool.SITE and site_type.is_empty():
		message.emit("Add a type in the Definitions window first.")
		return
	if tool == Tool.SITE:
		_start_site(point)
		return
	if tool == Tool.PASTE:
		_place_clipboard(point)
		return
	if tool == Tool.TEXT:
		var found := view.text_at(point)
		_moving_text = found > 0
		if _moving_text:
			select_text(found)
	if tool == Tool.BRUSH and not shift and selection.size() == 1 and map.locked.has(selection[0]):
		message.emit(LOCK_HINT)
		return
	_stroking = true
	_changed = Rect2i()
	_last = point
	_path = PackedVector2Array([point])
	if tool == Tool.BRUSH:
		if shift or selection.size() != 1:
			_paint_id = map.add_province()
			view.refresh_info()
		else:
			_paint_id = selection[0]
		_mirror_id = _find_mirror_id() if symmetry else 0
	elif tool == Tool.ERASE:
		_paint_id = 0
		_mirror_id = 0
	elif tool == Tool.LAND:
		_stroke_source = map.pixels().duplicate()
		_paint_id = map.add_province(map.default_terrain(true) if shift else assign_terrain)
		_mirror_id = _paint_id
		view.refresh_info()
	elif tool == Tool.BORDER:
		_stroke_source = map.pixels().duplicate()
	elif tool == Tool.RIVER:
		_river_started = false
	_continue_stroke(point)


## Province the mirrored stroke paints: the one opposite the selected province, or a new one.
func _find_mirror_id() -> int:
	if map.stats.has(_paint_id):
		var twin := map.province_at(map.mirror_point(map.center_of(_paint_id), symmetry))
		if twin > 0 and map.is_water(twin) == map.is_water(_paint_id):
			return twin
	var created := map.add_province(map.provinces[_paint_id]["terrain"])
	view.refresh_info()
	return created


func _mark_changed(area: Rect2i) -> void:
	if area.has_area():
		_changed = area if not _changed.has_area() else _changed.merge(area)


func _continue_stroke(point: Vector2) -> void:
	match tool:
		Tool.BRUSH, Tool.ERASE, Tool.LAND:
			var protected := _protected() if tool != Tool.ERASE else map.locked
			if symmetry:
				_mark_changed(map.paint(map.mirror_point(_last, symmetry), map.mirror_point(point, symmetry), brush_radius, _mirror_id, protected))
			_mark_changed(map.paint(_last, point, brush_radius, _paint_id, protected))
			view.refresh_pixels()
		Tool.BORDER:
			var moves := maxi(1, ceili(_last.distance_to(point) / maxf(brush_radius * 0.5, 2.0)))
			for i in range(1, moves + 1):
				var at := _last.lerp(point, float(i) / moves)
				_mark_changed(_rework_border(at, MapData.Symmetry.NONE))
				if symmetry:
					_mark_changed(_rework_border(map.mirror_point(at, symmetry), symmetry))
			view.refresh_pixels()
		Tool.RIVER:
			var moves := maxi(1, ceili(_last.distance_to(point) / 2.0))
			var changed := false
			for i in range(1, moves + 1):
				changed = _draw_river(_last.lerp(point, float(i) / moves)) or changed
			if changed:
				_changed = Rect2i(0, 0, 1, 1)
				view.refresh_info()
		Tool.SITE:
			map.sites[selected_site]["pos"] = point.clamp(Vector2.ZERO, Vector2(map.size) - Vector2.ONE)
			_changed = Rect2i(0, 0, 1, 1)
			view.refresh_info()
		Tool.ASSIGN:
			var steps := maxi(1, ceili(_last.distance_to(point) / 3.0))
			var changed := false
			for i in range(1, steps + 1):
				var at := _last.lerp(point, float(i) / steps)
				changed = _assign(map.province_at(at)) or changed
				if symmetry and view.mode in [MapView.Mode.TERRAIN, MapView.Mode.RESOURCE, MapView.Mode.FIELD]:
					changed = _assign(map.province_at(map.mirror_point(at, symmetry))) or changed
			if changed:
				_changed = Rect2i(0, 0, 1, 1)
				view.refresh_info()
		Tool.TEXT when _moving_text:
			if point != _last:
				map.texts[selected_text]["points"] = Transform2D(0.0, point - _last) * map.texts[selected_text]["points"]
				_changed = Rect2i(0, 0, 1, 1)
				view.refresh_info()
		Tool.LASSO, Tool.KNIFE, Tool.TEXT:
			if _path[-1].distance_to(point) * view.scale.x > 3.0:
				_path.append(point)
	_last = point
	_overlay.queue_redraw()


func _rework_border(at: Vector2, kind: MapData.Symmetry) -> Rect2i:
	if roughen:
		return map.roughen_borders(_stroke_source, at, brush_radius, kind, map.locked)
	return map.smooth_borders(at, brush_radius, map.locked)


## Grabs the site if on one, places a new one on an empty spot.
func _start_site(point: Vector2) -> void:
	var found := view.site_at(point)
	if found > 0:
		select_site(found)
		_stroking = true
		_changed = Rect2i()
		_last = point
		_path = PackedVector2Array([point])
		return
	if map.province_at(point) == 0:
		message.emit("Place the site on a region of the map.")
		return
	selected_site = map.add_site(site_type, point)
	var mirrored := map.mirror_point(point, symmetry)
	if symmetry and map.province_at(mirrored) > 0:
		map.add_site(site_type, mirrored)
	commit("%s placed" % map.site_types[site_type]["name"])


func _draw_river(at: Vector2) -> bool:
	var changed := _toggle_river(_border_near(at))
	if symmetry:
		changed = _toggle_river(_border_near(map.mirror_point(at, symmetry))) or changed
	return changed


## A river does not change if both of its sides are locked.
func _link_locked(key: int) -> bool:
	if not map.locked.has(key >> 24) or not map.locked.has(key & 0xFFFFFF):
		return false
	message.emit(LOCK_HINT)
	return true


func _toggle_river(key: int) -> bool:
	if key == 0 or _link_locked(key):
		return false
	if not _river_started:
		_river_started = true
		_river_add = not map.rivers.has(key)
	if map.rivers.has(key) == _river_add:
		return false
	if _river_add:
		map.rivers[key] = true
	else:
		map.rivers.erase(key)
	return true


## Key of the border between two land provinces nearest to the point (0 if none).
func _border_near(at: Vector2) -> int:
	var id := map.province_at(at)
	var reach := clampi(ceili(7.0 / view.scale.x), 2, 10)
	var best := 0
	var best_distance := INF
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var other := map.province_at(at + Vector2(x, y))
			var distance := x * x + y * y
			if other != id and distance < best_distance and distance <= reach * reach and map.can_have_river(id, other):
				best_distance = distance
				best = MapData.border_key(id, other)
	return best


func _finish_strait(from: Vector2, to: Vector2) -> void:
	if from.distance_to(to) * view.scale.x < 5.0:
		for strait: PackedVector2Array in map.straits:
			var closest := Geometry2D.get_closest_point_to_segment(to, strait[0], strait[1])
			if closest.distance_to(to) * view.scale.x < 9.0:
				map.straits.erase(strait)
				commit("Strait deleted")
				return
		message.emit("To add a strait, drag from one coast to the opposite coast.")
		return
	var problem := map.add_strait(map.province_at(from), map.province_at(to))
	if not problem.is_empty():
		message.emit(problem)
		return
	if symmetry:
		map.add_strait(map.province_at(map.mirror_point(from, symmetry)), map.province_at(map.mirror_point(to, symmetry)))
	commit("Strait added")


func _finish_stroke() -> void:
	_stroking = false
	match tool:
		Tool.BRUSH:
			if _changed.has_area():
				selection = [_paint_id]
				commit("Painted", _changed)
			else:
				# A stroke that started outside the map: take back the empty province that was added.
				map.prune()
		Tool.ERASE:
			if _changed.has_area():
				commit("Deleted", _changed)
		Tool.LAND:
			_finish_land()
		Tool.TEXT:
			_finish_text()
		Tool.ASSIGN:
			if _changed.has_area():
				commit("Assigned")
		Tool.LASSO:
			_finish_lasso()
		Tool.KNIFE:
			_finish_knife()
		Tool.BORDER:
			if _changed.has_area() and map.pixels() != _stroke_source:
				commit("Border fixed", _changed)
		Tool.RIVER:
			if _changed.has_area():
				commit("River updated")
			else:
				message.emit("For a river, move over the border between two land regions.")
		Tool.SITE:
			if _changed.has_area():
				commit("Site moved")
		Tool.STRAIT:
			_finish_strait(_path[0], _last)
	_path.clear()
	_overlay.queue_redraw()


## Turns the rough painted shape into land (or sea) with a jagged coast and divides it into regions.
func _finish_land() -> void:
	var terrain: String = map.provinces[_paint_id]["terrain"]
	var painted := map.pixels()
	var protected := _protected()
	map.provinces.erase(_paint_id)
	map.put_all(_stroke_source)
	var cells := PackedInt32Array()
	if _changed.has_area():
		var noise := FastNoiseLite.new()
		noise.seed = randi() & 0x7FFFFFFF
		noise.frequency = 0.06
		noise.fractal_octaves = 3
		var reach := minf(9.0, brush_radius * 0.6) if rough_coast else 0.0
		var area := _changed.grow(int(reach)).intersection(Rect2i(Vector2i.ZERO, map.size))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var i := y * map.size.x + x
				if protected.has(_stroke_source[i]):
					continue
				var inside := painted[i] == _paint_id
				if reach > 0.0:
					var from := Vector2i(x + roundi(noise.get_noise_2d(x, y) * reach * 1.6), y + roundi(noise.get_noise_2d(x + 700.0, y) * reach * 1.6)).clamp(Vector2i.ZERO, map.size - Vector2i.ONE)
					var j := from.y * map.size.x + from.x
					# No water should remain where it meets existing land.
					inside = painted[j] == _paint_id or (inside and protected.has(_stroke_source[j]))
				if inside:
					cells.append(i)
	if cells.size() < Shapes.CRUMB:
		view.refresh()
		message.emit("This place is already as you want it, locked or too small.")
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var water := map.is_water_terrain(terrain)
	var created := Shapes.fill(map, cells, cell_size * (2.2 if water else 1.0), terrain, group_size, rng)
	map.pixels_changed.emit()
	selection = []
	commit("Turned to sea" if water else "Land with %d regions added" % created.size())


func _finish_lasso() -> void:
	if _path.size() < 3:
		return
	var id := map.add_province()
	var area := map.fill_polygon(_path, id, _protected())
	if symmetry:
		var mirrored := PackedVector2Array()
		for point in _path:
			mirrored.append(map.mirror_point(point, symmetry))
		var protected := _protected()
		protected[id] = true
		area = area.merge(map.fill_polygon(mirrored, map.add_province(), protected))
	if not area.has_area() or map.pixels().find(id) < 0:
		map.provinces.erase(id)
		message.emit("This shape does not cover any area that can be painted.")
		return
	selection = [id]
	commit("New region drawn", area)


func _finish_knife() -> void:
	var area := _cut_along(_path)
	if not area.has_area():
		message.emit("The line did not split the region in two. Start outside one edge and finish outside the other.")
		return
	if symmetry:
		var mirrored := PackedVector2Array()
		for point in _path:
			mirrored.append(map.mirror_point(point, symmetry))
		var kept := selection.duplicate()
		var other := _cut_along(mirrored)
		if other.has_area():
			area = area.merge(other)
		selection = kept
	commit("Split", area)


## Cuts the province the line crosses the most; a selected province comes first.
func _cut_along(path: PackedVector2Array) -> Rect2i:
	var hits := {}
	for i in range(1, path.size()):
		for step in 8:
			var id := map.province_at(path[i - 1].lerp(path[i], step / 8.0))
			if id > 0:
				hits[id] = hits.get(id, 0.0) + path[i - 1].distance_to(path[i])
	var order := hits.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return hits[a] > hits[b])
	if selection.size() == 1 and hits.has(selection[0]):
		order.erase(selection[0])
		order.push_front(selection[0])
	for id: int in order:
		if not map.stats.has(id) or map.locked.has(id):
			continue
		var area: Rect2i = map.stats[id]["rect"]
		var created := map.cut(id, path)
		if not created.is_empty():
			selection = [id]
			selection.append_array(created)
			map.analyze(area)
			map.share_split(selection)
			return area
	return Rect2i()


func _assign(id: int) -> bool:
	if not map.provinces.has(id):
		return false
	if _owner_locked(id):
		message.emit(LOCK_HINT)
		return false
	var province: Dictionary = map.provinces[id]
	match view.mode:
		MapView.Mode.TERRAIN:
			if province["terrain"] != assign_terrain:
				province["terrain"] = assign_terrain
				return true
		MapView.Mode.RESOURCE:
			if map.resource_amount(id, view.active_resource()) != assign_amount:
				map.set_resource_amount(id, view.active_resource(), assign_amount)
				return true
		MapView.Mode.STATE, MapView.Mode.COUNTRY, MapView.Mode.REALM, MapView.Mode.LAYER:
			var kind := view._layer_shown()
			if map.is_water(id) or map.id_of(kind, id) == assign_groups[kind]:
				return false
			if map.assign(kind, id, assign_groups[kind]):
				return true
			message.emit("This place does not belong to any \"%s\" yet. Assign it in that view first." % map.layer(map.layer_below(kind)))
		MapView.Mode.FIELD:
			var key := view.active_field()
			if map.id_of(map.fields[key]["layer"], id) > 0 and not is_same(map.field_value(key, id), assign_value):
				map.set_field_value(key, id, assign_value)
				return is_same(map.field_value(key, id), assign_value)
	return false


## If assigning changes the record this province belongs to, one locked province in the record is enough.
func _owner_locked(id: int) -> bool:
	if map.locked.is_empty():
		return false
	var kind := view._layer_shown()
	if view.mode in [MapView.Mode.TERRAIN, MapView.Mode.RESOURCE] or kind == "province":
		return map.locked.has(id)
	var record := kind if view.mode == MapView.Mode.FIELD else map.layer_below(kind)
	var group := map.id_of(record, id)
	return map.locked.keys().any(func(other: int) -> bool: return map.id_of(record, other) == group)


func _protected() -> Dictionary:
	var result := map.locked.duplicate()
	if tool == Tool.LAND:
		# Land is protected when adding land, sea is protected when turning to sea.
		var water := map.is_water(_paint_id)
		for id: int in map.provinces:
			if id != _paint_id and map.is_water(id) == water:
				result[id] = true
		return result
	if protect == Protect.NONE:
		return result
	for id: int in map.provinces:
		if protect == Protect.FILLED or (protect == Protect.WATER) == map.is_water(id):
			result[id] = true
	if tool == Tool.BRUSH:
		result.erase(_paint_id)
		result.erase(_mirror_id)
	return result


func _to_map(point: Vector2) -> Vector2:
	return (point - view.position) / view.scale.x


func _zoom_at(point: Vector2, factor: float) -> void:
	var anchor := _to_map(point)
	var zoom := clampf(view.scale.x * factor, 0.15, 24.0)
	view.scale = Vector2.ONE * zoom
	view.position = point - anchor * zoom
	_needs_fit = false
	_overlay.queue_redraw()


func refresh_overlay() -> void:
	_overlay.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#17191c"))


func _draw_overlay() -> void:
	if map == null:
		return
	var zoom := view.scale.x
	if reference:
		_overlay.draw_texture_rect(reference, Rect2(view.position + reference_rect.position * zoom, reference_rect.size * zoom), false, Color(1, 1, 1, reference_opacity))
	if _path.size() >= 2 and (tool in [Tool.LASSO, Tool.KNIFE] or (tool == Tool.TEXT and not _moving_text)):
		var line := PackedVector2Array()
		for point in _path:
			line.append(view.position + point * zoom)
		if tool == Tool.LASSO:
			_overlay.draw_line(line[-1], line[0], Color(GOLD, 0.5), 1.5, true)
		_overlay.draw_polyline(line, GOLD, 2.0, true)
	if _stroking and tool == Tool.STRAIT:
		_overlay.draw_dashed_line(view.position + _path[0] * zoom, view.position + _last * zoom, GOLD, 2.0, 8.0)
	if tool == Tool.SITE and map.sites.has(selected_site):
		_overlay.draw_arc(view.position + map.sites[selected_site]["pos"] * zoom, clampf(zoom * 11.0, 12.0, 32.0) * 0.72, 0.0, TAU, 40, GOLD, 2.0, true)
	if tool == Tool.TEXT and map.texts.has(selected_text):
		var guide := MapData.text_curve(map.texts[selected_text]["points"])
		for i in guide.size():
			guide[i] = view.position + guide[i] * zoom
		_overlay.draw_polyline(guide, Color(GOLD, 0.6), 1.5, true)
	_draw_axis(zoom)
	_draw_locks(zoom)
	if frame_preview.has_area():
		_overlay.draw_rect(Rect2(view.position + Vector2(frame_preview.position) * zoom, Vector2(frame_preview.size) * zoom), GOLD, false, 2.0)
	var mouse := get_local_mouse_position()
	if tool == Tool.PASTE and not clipboard.is_empty() and Rect2(Vector2.ZERO, size).has_point(mouse):
		var extent := Vector2(clipboard["size"])
		_overlay.draw_set_transform(mouse, paste_angle, Vector2(-zoom if paste_flip else zoom, zoom))
		_overlay.draw_texture_rect(clipboard["image"], Rect2(-extent * 0.5, extent), false, Color(1, 1, 1, 0.75))
		_overlay.draw_rect(Rect2(-extent * 0.5, extent), Color(GOLD, 0.8), false, 1.5 / zoom)
		_overlay.draw_set_transform(Vector2.ZERO)
	if tool in [Tool.BRUSH, Tool.ERASE, Tool.BORDER, Tool.LAND] and Rect2(Vector2.ZERO, size).has_point(mouse):
		_overlay.draw_arc(mouse, brush_radius * zoom, 0.0, TAU, 64, Color(0, 0, 0, 0.6), 3.0, true)
		_overlay.draw_arc(mouse, brush_radius * zoom, 0.0, TAU, 64, Color("#ff8a7a") if tool == Tool.ERASE else Color.WHITE, 1.5, true)
	_draw_scale(zoom)


## Draws a small padlock in the middle of locked places; they thin out from afar.
func _draw_locks(zoom: float) -> void:
	var taken := {}
	for id: int in map.locked:
		var at := view.position + map.center_of(id) * zoom
		var cell := Vector2i((at / 26.0).floor())
		if taken.has(cell) or not Rect2(Vector2.ZERO, size).has_point(at):
			continue
		taken[cell] = true
		at += Vector2(0, 9)
		_overlay.draw_arc(at - Vector2(0, 3), 3.2, PI, TAU, 10, Color(0, 0, 0, 0.8), 4.0, true)
		_overlay.draw_rect(Rect2(at - Vector2(6, 4), Vector2(12, 10)), Color(0, 0, 0, 0.8))
		_overlay.draw_arc(at - Vector2(0, 3), 3.2, PI, TAU, 10, GOLD, 1.8, true)
		_overlay.draw_rect(Rect2(at - Vector2(5, 3), Vector2(10, 8)), GOLD)


func _draw_axis(zoom: float) -> void:
	if symmetry == MapData.Symmetry.NONE:
		return
	var area := Rect2(view.position, Vector2(map.size) * zoom)
	var center := area.get_center()
	if symmetry != MapData.Symmetry.TOP_BOTTOM:
		_overlay.draw_dashed_line(Vector2(center.x, area.position.y), Vector2(center.x, area.end.y), Color(GOLD, 0.7), 1.5, 10.0)
	if symmetry == MapData.Symmetry.TOP_BOTTOM:
		_overlay.draw_dashed_line(Vector2(area.position.x, center.y), Vector2(area.end.x, center.y), Color(GOLD, 0.7), 1.5, 10.0)
	if symmetry == MapData.Symmetry.ROTATE:
		_overlay.draw_arc(center, 14.0, 0.0, TAU * 0.8, 24, GOLD, 2.0, true)


func _draw_scale(zoom: float) -> void:
	var target := 120.0 / zoom * map.km_per_pixel
	var step := pow(10.0, floorf(log(target) / log(10.0)))
	for factor: float in [5.0, 2.0]:
		if step * factor <= target:
			step *= factor
			break
	var length := step / map.km_per_pixel * zoom
	var start := Vector2(16, size.y - 16)
	# The info box must not cover the scale.
	if info_box.visible and map.info_box.get("corner", 2) == 2:
		start.x += info_box.position.x + info_box.size.x * info_box.scale.x
	var font := get_theme_default_font()
	_overlay.draw_line(start, start + Vector2(length, 0), Color(0, 0, 0, 0.6), 5.0)
	_overlay.draw_line(start, start + Vector2(length, 0), Color.WHITE, 2.0)
	var caption := "%s km" % String.num(step, 2).trim_suffix(".0")
	_overlay.draw_string_outline(font, start - Vector2(0, 7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.6))
	_overlay.draw_string(font, start - Vector2(0, 7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
