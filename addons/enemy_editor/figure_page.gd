@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The page "Figures": puts an enemy together from parts, in three poses: calm, getting ready, hitting.
## The parts, the poses and the ready-made figures are lists that can be changed.

const Figures = preload("res://addons/battle_rows/figure_parts.gd")
const HERO := preload("res://mechanics/hero/hero.svg")
const PICTURES := "res://art/enemies/"

## func(key of an enemy): shows it on the page Enemies. take: func(figure) for the Enemy Maker.
var open := Callable()
var take := Callable()
## Key of the enemy this figure is for.
var wanted_by := ""
var for_maker := false
var figure := {}

var _layer := "body"
var _past: Array[Dictionary] = []
var _next: Array[Dictionary] = []
var _poses: HBoxContainer
var _layers: HFlowContainer
var _parts: HFlowContainer
var _colors_box: VBoxContainer
var _ready_ones: HFlowContainer
var _note: Label


func _build(into: Control) -> void:
	var all := VBoxContainer.new()
	into.add_child(all)
	var top := HFlowContainer.new()
	all.add_child(top)
	_undo_button = button(top, "Undo", undo)
	_redo_button = button(top, "Redo", redo)
	button(top, "Surprise me", func() -> void: change(func() -> void: figure = Figures.surprise()), "Any parts, any colors")
	button(top, "Other colors", func() -> void: change(func() -> void: figure["colors"] = Figures.surprise()["colors"]))
	button(top, "Keep this figure...", _ask_keep, "It is then one of the ready-made ones below, also for the Enemy Maker")
	button(top, "Change the parts...", func() -> void: open_definitions(Figures.FILE, figure["parts"].get(_layer, "")), "Your own drawings, and where they hang")
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(split)
	var left := scroll_box(split)
	left.get_parent().size_flags_stretch_ratio = 2.2
	var stage := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color("#5d566b")
	look.set_content_margin_all(6 * unit)
	stage.add_theme_stylebox_override("panel", look)
	left.add_child(stage)
	_poses = HBoxContainer.new()
	_poses.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(_poses)
	label(left, "Parts", "title")
	_layers = flow(left)
	_parts = flow(left)
	label(left, "Begin with", "title")
	_ready_ones = flow(left)
	var right := scroll_box(split)
	right.get_parent().custom_minimum_size.x = 210 * unit
	_colors_box = right
	_note = label(all, "", "dim")


func refresh() -> void:
	if not is_visible_in_tree():
		return
	if figure.is_empty():
		figure = Figures.from_list(MadeLists.records(Figures.FIGURES).keys()[0]) if MadeLists.records(Figures.FIGURES) else Figures.surprise()
	_fill_ready_ones()
	_show_all()


func show_figure(to: Dictionary) -> void:
	figure = to.duplicate(true)
	_past.clear()
	_next.clear()


## Everything that changes the figure goes through here.
func change(how: Callable) -> void:
	_past.append(figure.duplicate(true))
	_next.clear()
	how.call()
	_show_all.call_deferred()


func undo() -> void:
	_go(_past, _next)


func redo() -> void:
	_go(_next, _past)


func _go(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if from:
		to.append(figure.duplicate(true))
		figure = from.pop_back()
		_show_all()


func _show_all() -> void:
	_undo_button.disabled = _past.is_empty()
	_redo_button.disabled = _next.is_empty()
	_show_poses()
	_fill_parts()
	_fill_side()


func _show_poses() -> void:
	clear(_poses)
	var side := 150.0 * unit
	for pose: String in MadeLists.records(Figures.POSES):
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_poses.add_child(column)
		var face := TextureRect.new()
		face.texture = Figures.texture(figure, pose, side / 240.0)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(80 * unit, side)
		column.add_child(face)
		var name_of := caption(MadeLists.title(Figures.POSES, pose))
		name_of.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(name_of)


func _fill_parts() -> void:
	clear(_layers)
	for layer: String in Figures.LAYERS:
		var item := button(_layers, Figures.LAYERS[layer], func() -> void:
			_layer = layer
			_fill_parts.call_deferred())
		item.toggle_mode = true
		item.button_pressed = layer == _layer
		if figure["parts"].get(layer, "") == "":
			item.modulate = Color(1, 1, 1, 0.65)
	clear(_parts)
	for key: String in ([""] if _layer != "body" else []) + Figures.parts_of(_layer):
		# The whole figure with this part, so that one sees how it would look.
		var tried := figure.duplicate(true)
		tried["parts"][_layer] = key
		var put := func() -> void: change(func() -> void:
			if key:
				figure["parts"][_layer] = key
			else:
				figure["parts"].erase(_layer))
		_face_button(_parts, tried, MadeLists.title(Figures.PARTS, key) if key else "Nothing", figure["parts"].get(_layer, "") == key, put)


func _face_button(parent: Control, shown: Dictionary, title: String, is_on: bool, action: Callable) -> Button:
	var item := button(parent, title, action)
	item.icon = Figures.texture(shown, "calm", 0.3 * unit)
	item.expand_icon = true
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	item.custom_minimum_size = Vector2(88, 92) * unit
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.add_theme_font_size_override("font_size", roundi(get_theme_default_font_size() * 0.85))
	item.tooltip_text = title
	item.toggle_mode = true
	item.button_pressed = is_on
	plain_icon(item)
	return item


func _fill_ready_ones() -> void:
	clear(_ready_ones)
	for key: String in MadeLists.records(Figures.FIGURES):
		var shown := Figures.from_list(key)
		_face_button(_ready_ones, shown, MadeLists.title(Figures.FIGURES, key), false, func() -> void: change(func() -> void: figure = shown.duplicate(true))).toggle_mode = false


func _fill_side() -> void:
	clear(_colors_box)
	label(_colors_box, "Colors", "title")
	for key: String in Figures.COLORS:
		var pick := ColorPickerButton.new()
		pick.color = figure["colors"].get(key, Figures.START_COLORS[key])
		pick.custom_minimum_size = Vector2(60, 28) * unit
		pick.popup_closed.connect(func() -> void:
			if pick.color != figure["colors"].get(key, Figures.START_COLORS[key]):
				change(func() -> void: figure["colors"][key] = pick.color))
		choice_row(_colors_box, Figures.COLORS[key], pick)
	label(_colors_box, "Shape", "title")
	for pair: Array in [["wide", "Width"], ["high", "Height"]]:
		var box := number_box(roundf(figure.get(pair[0], 1.0) * 100.0), 40, 200, 5, func(to: float) -> void: change(func() -> void: figure[pair[0]] = to / 100.0))
		box.suffix = "%"
		choice_row(_colors_box, pair[1], box)
	var shade := CheckBox.new()
	shade.text = "Shadow on the floor"
	shade.button_pressed = figure.get("shadow", true)
	shade.toggled.connect(func(on: bool) -> void: change(func() -> void: figure["shadow"] = on))
	_colors_box.add_child(shade)
	button(_colors_box, "Change the poses...", func() -> void: open_definitions(Figures.POSES["file"]), "How it bends while it gets ready and hits")
	label(_colors_box, "Whose picture", "title")
	if for_maker:
		button(_colors_box, "✓ Back to the Enemy Maker", func() -> void:
			for_maker = false
			take.call(figure.duplicate(true)))
		return
	var things: Array[Dictionary] = []
	var all := EnemyDef.all()
	for key: String in all:
		things.append({"key": key, "title": all[key].name, "group": "", "icon": all[key].picture})
	if not all.has(wanted_by):
		wanted_by = things[0]["key"] if things else ""
	if things.is_empty():
		label(_colors_box, "There are no enemies yet.", "dim")
		return
	_colors_box.add_child(picker(things, wanted_by, func(key: String) -> void: wanted_by = key))
	button(_colors_box, "✓ Give it these pictures", give, "Calm for the enemy; the other two for all its attacks. The pictures it had stay in the project.")


## Writes the pictures and puts them into the enemy.
func give() -> void:
	var foe := EnemyDef.read(wanted_by)
	if foe == null:
		return
	_note.text = "Drawing..."
	var pictures: Dictionary = await write_pictures(figure, wanted_by, get_tree())
	put_pictures(foe, pictures)
	save(foe)
	_note.text = "%s has its new pictures: %s" % [foe.name, pictures["calm"].resource_path if pictures.get("calm") else "?"]
	if open.is_valid():
		open.call(wanted_by)


## pose -> picture. Names that are taken get a number, so nothing is lost.
static func write_pictures(from: Dictionary, name: String, tree: SceneTree) -> Dictionary:
	var free := name
	var number := 2
	while FileAccess.file_exists(PICTURES + free + ".svg"):
		free = "%s_%d" % [name, number]
		number += 1
	var paths := Figures.write(from, PICTURES, free)
	await Icons.take_in(PackedStringArray(paths.values()), tree)
	var result := {}
	for pose: String in paths:
		result[pose] = load(paths[pose])
	return result


static func put_pictures(foe: EnemyDef, pictures: Dictionary) -> void:
	foe.picture = pictures.get("calm")
	for attack: EnemyAttack in foe.attacks:
		if attack:
			attack.ready_picture = pictures.get("ready")
			attack.hit_picture = pictures.get("hit")


func _ask_keep() -> void:
	var ask := ConfirmationDialog.new()
	ask.title = "Keep this figure"
	ask.ok_button_text = "Keep"
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Its name"
	ask.add_child(name_edit)
	ask.register_text_enter(name_edit)
	add_child(ask)
	ask.confirmed.connect(func() -> void: keep(name_edit.text))
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free())
	ask.popup_centered(Vector2i(roundi(320 * unit), 0))
	name_edit.grab_focus()


func keep(title: String) -> void:
	title = title.strip_edges()
	if title == "":
		return
	var window := _boxes()
	window.source = source()
	var kept := window.own_list(Figures.FIGURES)
	var key := plain(title) if plain(title) else "figure"
	var record: Dictionary = kept.records.get(key, {}).duplicate()
	record.merge({"name": title}, true)
	record.merge(figure.duplicate(true), true)
	kept.records[key] = record
	window._save(kept)
	_fill_ready_ones()
