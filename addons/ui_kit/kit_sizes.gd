@tool
## A window that shows the interface side by side at several screen sizes. Lists the parts that overflow.
## In a project in "expand" mode the area the game sees grows as the screen gets wider; this window imitates that.
extends Window

## [name, width, height]: 648 is the base height.
const SIZES := [["Wide screen 16:9", 1152, 648], ["Ultrawide 21:9", 1512, 648], ["Old screen 4:3", 1152, 864], ["Vertical phone", 1152, 2048]]

var problems: Array[String] = []
var _views: Array[SubViewport] = []
var _list: Label


func _init() -> void:
	title = "Try screen sizes"
	size = Vector2i(960, 720)
	min_size = Vector2i(600, 400)
	wrap_controls = false
	transient = true
	exclusive = false
	close_requested.connect(queue_free)


func show_scene(root: Node, pixel := false) -> void:
	var back := ColorRect.new()
	back.color = Color("#1d2026")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var expand := str(ProjectSettings.get_setting("display/window/stretch/aspect", "keep")) in ["expand", "keep_width", "keep_height"]
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "How the interface looks at different screen ratios. Parts stuck to a corner should stay in the corner, centered ones in the center." if expand else "The project is in \"keep\" mode: other screens get black bars at the sides and the interface does not move. It is still shown below."
	info.modulate.a = 0.75
	column.add_child(info)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	column.add_child(grid)
	for entry: Array in SIZES:
		var box := VBoxContainer.new()
		grid.add_child(box)
		var name_label := Label.new()
		name_label.text = "%s  (%d×%d)" % [entry[0], entry[1], entry[2]]
		box.add_child(name_label)
		var holder := SubViewportContainer.new()
		holder.stretch = true
		holder.stretch_shrink = 1
		var port := SubViewport.new()
		port.size = Vector2i(entry[1], entry[2])
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		port.transparent_bg = false
		if pixel:
			port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		_views.append(port)
		var shown := TextureRect.new()
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		var wide := 440.0 if entry[2] <= entry[1] else 200.0
		shown.custom_minimum_size = Vector2(wide, wide * entry[2] / entry[1])
		box.add_child(shown)
		add_child(port)
		var floor_color := ColorRect.new()
		floor_color.color = Color("#3d4a3a")
		floor_color.set_anchors_preset(Control.PRESET_FULL_RECT)
		floor_color.size = Vector2(entry[1], entry[2])
		port.add_child(floor_color)
		var copy := root.duplicate(Node.DUPLICATE_SIGNALS | Node.DUPLICATE_GROUPS | Node.DUPLICATE_USE_INSTANTIATION)
		_strip(copy)
		port.add_child(copy)
		shown.texture = port.get_texture()
	_list = Label.new()
	_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_list)
	_check.call_deferred()


## Removes the scripts of the copy (game code must not run in the editor); the kit's scripts stay because they are @tool.
func _strip(node: Node) -> void:
	var script: Script = node.get_script()
	if script and not script.is_tool():
		node.set_script(null)
	for child in node.get_children():
		_strip(child)


func _check() -> void:
	for i in 3:
		await get_tree().process_frame
	problems.clear()
	for i in _views.size():
		var port := _views[i]
		var area := Rect2(Vector2.ZERO, Vector2(port.size))
		for node in port.find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree() or control is ColorRect or control.get_parent() is Container:
				continue
			var rect := control.get_global_rect()
			if rect.size.x < 2 or rect.size.y < 2:
				continue
			if not area.grow(1).encloses(rect):
				problems.append("%s: \"%s\" leaves the screen" % [SIZES[i][0], control.name])
	_list.text = "No problems: everything fits on the screen at every size." if problems.is_empty() else "Warning:\n• " + "\n• ".join(problems.slice(0, 12))
	_list.add_theme_color_override("font_color", Color("#8fe388") if problems.is_empty() else Color("#ffb070"))
