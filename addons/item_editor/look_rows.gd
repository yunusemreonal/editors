@tool
extends VBoxContainer
## Rows for choosing the parts of a drawn weapon: heads, guards and so on as small pictures, materials and colors.
## The New weapon page and the Picture tab both have them.

signal look_changed(look: Dictionary)

const Drawer = preload("weapon_drawer.gd")
const Lists = preload("weapon_lists.gd")

## The Items screen.
var screen: Control
var look := {}
## Which families can be chosen; empty: the family stays as it is.
var families := []

var _is_filling := false


func show_look(to: Dictionary) -> void:
	look = Drawer.whole(to)
	_fill()


func _change(settings: Dictionary, rebuild := true) -> void:
	look.merge(settings, true)
	look_changed.emit(look)
	if rebuild:
		_fill.call_deferred()


func _fill() -> void:
	screen.clear(self)
	var family: String = look["family"]
	if families:
		var families_now := families.filter(func(one: String) -> bool: return not Lists.parts("head", one).is_empty())
		_thumbs("Kind", "family", families_now, func(one: String) -> String: return Drawer.icon(look.merged({"family": one, "head": Lists.parts("head", one)[0]}, true)), func(one: String) -> void: _change({"family": one, "head": Lists.parts("head", one)[0]}), Lists.FAMILIES)
	_thumbs("Head", "head", Lists.parts("head", family), func(one: String) -> String: return Drawer.icon(look.merged({"head": one}, true)))
	var sizes: HFlowContainer = screen.flow(self)
	_slider(sizes, "Length", "long", 0.25, 1.0)
	_slider(sizes, "Width", "wide", 0.5, 1.6)
	_materials()
	if Drawer.has(look, "guard"):
		_thumbs("Guard", "guard", Lists.parts("guard"), func(one: String) -> String: return Drawer.piece(look.merged({"guard": one, "light": "light_none"}, true), 36, 24))
	if Drawer.has(look, "pommel"):
		_thumbs("End", "pommel", Lists.parts("pommel"), func(one: String) -> String: return Drawer.piece(look.merged({"pommel": one}, true), 48, 24))
	var top := Drawer.top_of(look) - 2.0
	if Drawer.has(look, "mark"):
		_thumbs("On it", "mark", Lists.parts("mark"), func(one: String) -> String: return Drawer.piece(look.merged({"mark": one, "light": "light_none"}, true), top, 32))
	_thumbs("Light", "light", Lists.parts("light"), func(one: String) -> String: return Drawer.piece(look.merged({"light": one}, true), top, 32))
	var more: HFlowContainer = screen.flow(self)
	screen.button(more, "Draw a shape...", func() -> void: screen.open_shape(look["head"]), "The page Shapes: own heads, guards, lights... or changing these")
	screen.button(more, "Change the materials...", func() -> void: screen.open_definitions(Lists.MATERIALS["file"], look.get("material", "")))


func _row(title: String) -> HFlowContainer:
	var row := HBoxContainer.new()
	add_child(row)
	var name_of: Label = screen.caption(title, 52)
	name_of.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(name_of)
	return screen.flow(row)


## A row of small pictures; the chosen one is pressed.
func _thumbs(title: String, key: String, names: Array, draw: Callable, pick := Callable(), list := Lists.PARTS) -> void:
	var row := _row(title)
	for one: String in names:
		var made: Button = screen.button(row, "", pick.bind(one) if pick.is_valid() else func() -> void: _change({key: one}), MadeLists.title(list, one))
		made.icon = Drawer.texture(draw.call(one), 0.75 * screen.unit)
		made.expand_icon = true
		made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.custom_minimum_size = Vector2(38, 38) * screen.unit
		made.toggle_mode = true
		made.button_pressed = look[key] == one
		screen.plain_icon(made)


func _slider(row: Control, title: String, key: String, low: float, high: float) -> void:
	var box := HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	box.add_child(screen.caption(title, 52))
	var made := HSlider.new()
	made.min_value = low
	made.max_value = high
	made.step = 0.01
	made.value = look[key]
	made.custom_minimum_size.x = 100 * screen.unit
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.value_changed.connect(func(to: float) -> void: _change({key: to}, false))
	made.drag_ended.connect(func(_changed: bool) -> void: _fill.call_deferred())
	box.add_child(made)


func _materials() -> void:
	var row := _row("Made of")
	for one: String in MadeLists.records(Lists.MATERIALS):
		var made: Button = screen.button(row, "", func() -> void: _change(Drawer.made_of(one)), MadeLists.title(Lists.MATERIALS, one))
		made.icon = screen.dot(MadeLists.value(Lists.MATERIALS, one, "color"))
		made.toggle_mode = true
		made.button_pressed = look["material"] == one and Color(str(look["metal"])).is_equal_approx(MadeLists.value(Lists.MATERIALS, one, "color"))
		screen.plain_icon(made)
	row = _row("Colors")
	for one: Array in [["metal", "Head"], ["trim", "Fittings"], ["grip", "Grip"], ["glow", "Light"]]:
		var made := ColorPickerButton.new()
		made.text = " "
		made.color = Color(str(look[one[0]]))
		made.edit_alpha = false
		made.tooltip_text = one[1]
		made.custom_minimum_size = Vector2(40, 24) * screen.unit
		made.color_changed.connect(func(to: Color) -> void: _change({one[0]: "#" + to.to_html(false)}, false))
		made.popup_closed.connect(func() -> void: _fill.call_deferred())
		row.add_child(made)
		row.add_child(screen.caption(one[1]))
