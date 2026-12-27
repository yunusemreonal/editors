@tool
extends VBoxContainer
## The "Picture" tab of the Items screen: puts the picture of a weapon together from parts and shows it in the hand.
## Nothing is saved before "Use this picture". Pictures that were drawn here can be opened again: their parts are
## kept inside the file.

const Drawer = preload("weapon_drawer.gd")
const Recipes = preload("weapon_recipes.gd")
const LookRows = preload("look_rows.gd")
const View = preload("move_view.gd")

## The Items screen.
var screen: Control
var look := {}
var rows: LookRows

var _none: Label
var _start: Button
var _parts: VBoxContainer
var _icon: TextureRect
var _small: TextureRect
var _held: TextureRect
var _use: Button
var _state: Label
var _view: View
## The item whose parts are shown.
var _of: GearItem
var _is_changed := false


func build(owner_screen: Control) -> void:
	screen = owner_screen
	name = "Picture"
	var unit: float = screen.unit
	_none = screen.label(self, "", "dim")
	_start = screen.button(self, "Draw one", draw_new)
	_start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_parts = VBoxContainer.new()
	_parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_parts)
	var top := HBoxContainer.new()
	_parts.add_child(top)
	_icon = _box(top, Vector2(110, 110))
	_held = _box(top, Vector2(36, 110))
	_held.tooltip_text = "In the hand"
	_small = _box(top, Vector2(26, 26))
	_small.tooltip_text = "As small as in the bag"
	_view = View.new()
	_view.unit = unit
	_view.custom_minimum_size = Vector2(140, 110) * unit
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_view)
	var line: HFlowContainer = screen.flow(_parts)
	_use = screen.button(line, "Use this picture", use_it, "Writes both pictures, the one of the item and the one in the hand")
	screen.button(line, "Another look", another, "Other parts by chance; they fit the weapon and its rarity")
	_state = screen.caption("")
	_state.modulate = Color(1, 1, 1, 0.65)
	line.add_child(_state)
	rows = LookRows.new()
	rows.screen = screen
	rows.families = Drawer.HEADS.keys()
	screen.scroll_box(_parts).add_child(rows)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.look_changed.connect(func(to: Dictionary) -> void:
		look = to
		_is_changed = true
		show_numbers())


func _box(parent: Control, side: Vector2) -> TextureRect:
	var made := TextureRect.new()
	made.custom_minimum_size = side * screen.unit
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(made)
	return made


func item() -> GearItem:
	return screen.def


func show_item() -> void:
	var of := item()
	if of != _of:
		_of = of
		look = {}
		_is_changed = false
	if of and look.is_empty() and of.icon:
		look = Drawer.read(of.icon.resource_path)
	var can: bool = of != null and (Recipes.is_weapon(of) or of.held != null)
	_parts.visible = can and not look.is_empty()
	_none.visible = not _parts.visible
	_start.visible = can and look.is_empty()
	_none.text = "Only weapons are drawn from parts. For anything else click the picture on the left: it opens the Icon Maker." if not can else "The picture of %s was not drawn here, so its parts are not known. A new one can be drawn instead; the old one stays in its folder." % of.name
	if _parts.visible:
		rows.show_look(look)
		show_numbers()


func show_numbers() -> void:
	if not _parts.visible:
		return
	_icon.texture = Drawer.texture(Drawer.icon(look), 2.0)
	_small.texture = _icon.texture
	_held.texture = Drawer.texture(Drawer.held(look), 2.0)
	_use.disabled = not _is_changed
	_state.text = "Not saved yet" if _is_changed else ""
	var with: Dictionary = screen.numbers_with_item()
	if with.get("kit"):
		with["kit"].held = _held.texture
	_view.with = with
	_view.foe = screen.somebody()
	_view.start()


func _tier() -> int:
	return maxi(screen.rarities().find(item().rarity), 0)


func _glow() -> Color:
	return screen.damage_kinds().get(item().damage_kind, Color("#ff8a3c"))


func draw_new() -> void:
	look = Recipes.look_for(Recipes.guess_kind(item()), item().damage_kind, _tier(), _glow())
	_is_changed = true
	show_item()


## Stays the same kind of weapon.
func another() -> void:
	var family: String = look["family"]
	var kind := Recipes.guess_kind(item())
	if Recipes.KINDS[kind]["family"] != family:
		for one: String in Recipes.KINDS:
			if Recipes.KINDS[one]["family"] == family:
				kind = one
				break
	look = Recipes.look_for(kind, item().damage_kind, _tier(), _glow())
	_is_changed = true
	show_item()


func use_it() -> void:
	var of := item()
	screen.remember()
	_is_changed = false
	_use.disabled = true
	await write_for(of, look, of.name)
	if screen.def == of:
		screen.changed(true)


## Draws the pictures of an item. Over its own ones if they were drawn here and no other item has them; otherwise
## it gets new files. Call remember() before: Undo then also brings the old pictures back.
func write_for(of: GearItem, to: Dictionary, title: String) -> void:
	var files := PackedStringArray()
	var old := PackedStringArray([of.icon.resource_path if of.icon else "", of.held.resource_path if of.held else ""])
	if _is_own(of, old):
		if screen.def == of:
			screen.keep_pictures(old)
		files = Drawer.write(to, old[0], old[1])
	else:
		files = Drawer.save(to, screen.plain(title) if screen.plain(title) else "weapon")
	await screen.import_files(files)
	if files.size() == 2 and ResourceLoader.exists(files[0]) and ResourceLoader.exists(files[1]):
		of.icon = load(files[0])
		of.held = load(files[1])


func _is_own(of: GearItem, files: PackedStringArray) -> bool:
	for file in files:
		if not file.begins_with(Drawer.FOLDER) or Drawer.read(file).is_empty():
			return false
	for other: GearItem in screen._items.values():
		if other != of and (other.icon and files.has(other.icon.resource_path) or other.held and files.has(other.held.resource_path)):
			return false
	return true
