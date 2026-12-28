@tool
extends "unit_page.gd"
## The "Armor classes" page: the classes and, for the selected one, what every unit does to it.


func folder() -> String:
	return ArmorDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is ArmorDef


func keys() -> PackedStringArray:
	return PackedStringArray(Battle.armors().keys())


func thing_name() -> String:
	return "armor class"


func definitions_tab() -> String:
	return "ArmorDef"


func groups() -> Dictionary:
	return {}


func group_of(_thing: Resource) -> String:
	return ""


func make_new(title: String) -> Resource:
	var made := ArmorDef.new()
	made.name = title
	made.order = Battle.armors().values().reduce(func(most: int, other: ArmorDef) -> int: return maxi(most, other.order + 1), 0)
	return made


func build_more(_above: Container) -> void:
	pass


func table_columns() -> Array[Dictionary]:
	return []


func problems_of(thing: Resource) -> PackedStringArray:
	var key: String = thing.id()
	if not Battle.units().values().any(func(other: UnitDef) -> bool: return other.attacking.has(key) or other.defending.has(key)):
		return ["No unit can hurt this class."]
	return []


func duplicate_selected() -> void:
	var from: String = def.id()
	var copy: Resource = def.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	copy.name = def.name + " copy"
	copy.order = def.order
	var key := write_new(copy, copy.name)
	for other: UnitDef in Battle.units().values():
		for side: Dictionary in [other.attacking, other.defending]:
			if side.has(from):
				side[key] = side[from]
		save(other)
	scan()
	select(key)


func _users(key: String) -> Array:
	return Battle.units().values().filter(func(other: UnitDef) -> bool: return other.armor == key)


func _delete_note(key: String) -> String:
	var users := _users(key)
	var left := Array(keys()).filter(func(other: String) -> bool: return other != key)
	if users.is_empty() or left.is_empty():
		return ""
	return "These units become %s: %s" % [read(left[0]).name, ", ".join(users.map(func(other: UnitDef) -> String: return other.title()))]


## Units keep nothing of a class that is gone.
func delete_selected() -> void:
	var gone: String = def.id()
	var left := Array(keys()).filter(func(other: String) -> bool: return other != gone)
	for other: UnitDef in Battle.units().values():
		other.attacking.erase(gone)
		other.defending.erase(gone)
		if other.armor == gone and left:
			other.armor = left[0]
		for terrain: String in other.terrains.keys():
			if other.terrains[terrain].armor == gone:
				other.terrains[terrain].armor = ""
				if other.terrains[terrain].is_usual():
					other.terrains.erase(terrain)
		save(other)
	var path := def.resource_path
	def = null
	_history.clear()
	OS.move_to_trash(ProjectSettings.globalize_path(path))
	scan()
	refresh()


func build_form(box: VBoxContainer) -> void:
	_usual.clear()
	form(box, def, {
		"look": ["Name", func(to: Control, title: String) -> void: look_row(to, title, "What it is")],
		"order": ["Place", _build_order],
		"strengths": ["Who can hurt it", _build_strengths],
	})


func _build_order(to: Control, title: String) -> void:
	var row := HBoxContainer.new()
	var at := Array(keys()).find(def.id())
	button(row, "▲", move.bind(-1), "Further to the left in the tables").disabled = at <= 0
	button(row, "▼", move.bind(1), "Further to the right in the tables").disabled = at >= keys().size() - 1
	row.add_child(caption("%d. of %d" % [at + 1, keys().size()]))
	titled(to, title, row)


func move(by: int) -> void:
	var order := Array(keys())
	var at := order.find(def.id())
	var other: String = order[at + by]
	order[at + by] = order[at]
	order[at] = other
	for i in order.size():
		var each: ArmorDef = read(order[i])
		each.order = i
		save(each)
	refresh()


## Every unit with its strength against this class. Undo does not reach into the units.
func _build_strengths(to: Control, title: String) -> void:
	label(to, title, "title")
	label(to, "Damage one of them does to this class per round, written into the units. Empty: it cannot hit it.", "dim")
	var grid := GridContainer.new()
	grid.columns = 4
	to.add_child(grid)
	for words in ["", "", "Attacking", "Defending"]:
		var head := caption(words)
		head.modulate = Color(1, 1, 1, 0.65)
		grid.add_child(head)
	var all := Battle.units()
	for key: String in all:
		var other: UnitDef = all[key]
		var picture := TextureRect.new()
		picture.texture = other.icon
		picture.custom_minimum_size = Vector2(24, 24) * unit
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		grid.add_child(picture)
		grid.add_child(caption(other.title(), 130))
		for side in ["attacking", "defending"]:
			var edit := cell(other.get(side).get(def.id(), 0.0), "%s, %s" % [other.title(), side], 0.5, func(amount: float) -> void:
				set_strength(other, side, def.id(), amount)
				save_unit(other), 0.0, func() -> String: return "–")
			grid.add_child(edit)


## Not at every letter.
func save_unit(other: UnitDef) -> void:
	if not other.has_meta("saving"):
		other.set_meta("saving", true)
		await get_tree().create_timer(0.4).timeout
		other.remove_meta("saving")
		if FileAccess.file_exists(other.resource_path):
			save(other)


func build_facts(box: VBoxContainer) -> void:
	label(box, "Units of this class", "title")
	var users := _users(def.id())
	label(box, "\n".join(users.map(func(other: UnitDef) -> String: return other.title())) if users else "None yet. A unit chooses its class on the page Units.", "" if users else "dim")
	var there := PackedStringArray()
	for other: UnitDef in Battle.units().values():
		for terrain: String in other.terrains:
			if other.terrains[terrain].armor == def.id():
				there.append("%s on %s" % [other.title(), _terrains.get(terrain, {}).get("name", terrain)])
	if there:
		label(box, "Only on a terrain", "title")
		label(box, "\n".join(there))
