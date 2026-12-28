@tool
extends "res://addons/value_rows/value_screen.gd"
## What the screens about fighting share: rows for effects, powers, kinds of damage and protection,
## and what the player wears while something is tried. The Items, Effects, Sets and Enemies screens extend it.

const PANEL := Color(1, 1, 1, 0.05)

## The numbers of the player without any item: name -> value of game/values.gd.
var plain_numbers := {}
## What the player wears while something is tried, place by place ("" = nothing).
var outfit: Array[String] = []

const EnemySource = preload("res://addons/battle_rows/enemy_source.gd")

## Title of a section -> is it open?
var _open := {}


## The lists behind a fight can be changed from every screen that uses them.
func source() -> DefinitionSource:
	return EnemySource.new()


func read_plain() -> void:
	plain_numbers.clear()
	for value: Dictionary in Store.list():
		plain_numbers[value["name"]] = value["value"]


# --- Small parts --------------------------------------------------------------


func scroll_box(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Room for the bar all the time. Otherwise it comes, the screen gets wider, a text needs fewer lines, the bar goes
	# away, the screen gets narrower... without end, until the editor crashes.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


## For a wide table: on a small screen it is moved sideways instead of making everything wider.
func sideways(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	return scroll


## A title that can be clicked to hide or show what is below it.
func section(parent: Control, title: String, open := true) -> VBoxContainer:
	var head := Button.new()
	head.flat = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_theme_color_override("font_color", TITLE_COLOR)
	parent.add_child(head)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	box.visible = _open.get(title, open)
	head.text = ("▾ " if box.visible else "▸ ") + title
	head.pressed.connect(func() -> void:
		box.visible = not box.visible
		_open[title] = box.visible
		head.text = ("▾ " if box.visible else "▸ ") + title)
	return box


## The same, side by side with others if there is room. parent: made with flow().
func side_section(parent: Control, title: String, open := true) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 236 * unit
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	return section(column, title, open)


## A slightly lighter surface for things that belong together.
func card(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = PANEL
	look.set_corner_radius_all(roundi(4 * unit))
	look.set_content_margin_all(6 * unit)
	panel.add_theme_stylebox_override("panel", look)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	return box


func flow(parent: Control) -> HFlowContainer:
	var made := HFlowContainer.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(made)
	return made


## A row with a name of a fixed width in front.
func numbers_row(parent: Control, target: Resource, key: String, low: float, high: float, step: float, before: String, after := "", tip := "", rebuild := false) -> void:
	var row := number(target, key, low, high, step, before, after, 110)
	row.tooltip_text = tip
	for child: Control in row.get_children():
		child.tooltip_text = tip
	if rebuild:
		for child in row.get_children():
			if child is SpinBox:
				child.value_changed.connect(func(_to: float) -> void: changed(true))
	parent.add_child(row)


## 0.25 shown as 25 %.
func percent_row(parent: Control, target: Resource, key: String, before: String, after := "%", tip := "", width := 110.0, most := 100.0) -> void:
	var row := HBoxContainer.new()
	row.tooltip_text = tip
	parent.add_child(row)
	if before:
		row.add_child(caption(before, width))
	row.add_child(number_box(target.get(key) * 100.0, 0, most, 1, func(to: float) -> void:
		remember()
		target.set(key, maxf(to / 100.0, 0.0))
		changed()))
	row.add_child(caption(after))


func tick(parent: Control, target: Resource, key: String, text: String, tip := "", rebuild := false) -> void:
	var made := CheckBox.new()
	made.text = text
	made.tooltip_text = tip
	made.button_pressed = target.get(key)
	made.toggled.connect(func(on: bool) -> void:
		remember()
		target.set(key, on)
		changed(rebuild))
	parent.add_child(made)


## Pick list for an enum.
func choice(target: Resource, key: String, names: Array, rebuild := false) -> OptionButton:
	return options(names, target.get(key), func(to: int) -> void:
		remember()
		target.set(key, to)
		changed(rebuild))


func choice_row(parent: Control, before: String, made: Control, tip := "") -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(caption(before, 110))
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.tooltip_text = tip
	row.add_child(made)


## Like picture_slot, for something other than the thing that is edited. title: also the name of a new picture.
func picture_of(parent: Control, target: Resource, key: String, title: String, side := 56.0) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(column)
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(side, side) * unit
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.icon = target.get(key)
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.text = "" if slot.icon else "+"
	slot.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove.\nEmpty: the usual picture."
	plain_icon(slot)
	var put := func(picture: Texture2D) -> void:
		remember()
		target.set(key, picture)
		changed(true)
	slot.pressed.connect(func() -> void:
		var stand_in := IconTarget.new()
		stand_in.name = "%s %s" % [def.name, title]
		stand_in.icon = target.get(key)
		make_picture_for(stand_in, func() -> void: put.call(stand_in.icon)))
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			put.call(null))
	slot.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: put.call(dropped_picture(data)))
	column.add_child(slot)
	column.add_child(caption(title))


func sound_of(parent: Control, target: Resource, key := "sound") -> void:
	if not Engine.is_editor_hint():
		return
	var sound := EditorResourcePicker.new()
	sound.base_type = "AudioStream"
	sound.edited_resource = target.get(key)
	sound.resource_changed.connect(func(to: Resource) -> void:
		remember()
		target.set(key, to)
		changed())
	parent.add_child(sound)


# --- Kinds of damage, effects, enemies ----------------------------------------


## Kind of damage -> its color.
func damage_kinds() -> Dictionary:
	return BattleLists.colors()


## usual: what an empty one means.
func kind_picker(target: Resource, key: String, usual := "") -> OptionButton:
	if usual == "":
		usual = BattleLists.damage_name(BattleLists.PLAIN)
	var made := record_picker(BattleLists.DAMAGE, target.get(key), func(to: String) -> void:
		remember()
		target.set(key, to)
		changed(true), usual)
	# Nothing chosen already means this one.
	if usual == BattleLists.damage_name(BattleLists.PLAIN) and target.get(key) != BattleLists.PLAIN:
		for at in range(made.item_count - 1, 0, -1):
			if made.get_item_metadata(at) is String and made.get_item_metadata(at) == BattleLists.PLAIN:
				made.remove_item(at)
	return made


func effect_picker(target: Resource, key: String, nothing := "No effect") -> OptionButton:
	var things: Array[Dictionary] = []
	if nothing:
		things.append({"key": "", "title": nothing, "group": ""})
	var all := EffectDef.all()
	for one in all:
		things.append({"key": one, "title": all[one].name, "group": "", "icon": all[one].icon if all[one].icon else dot(all[one].color)})
	return _pick_into(things, target, key)


func enemy_picker(target: Resource, key: String) -> OptionButton:
	var things: Array[Dictionary] = []
	var all := EnemyDef.all()
	for one in all:
		things.append({"key": one, "title": all[one].name, "group": "", "icon": all[one].picture})
	return _pick_into(things, target, key)


## Items that are only carried or used come here, too. nothing: "" for none.
func item_picker(target: Resource, key: String, nothing := "") -> OptionButton:
	var things: Array[Dictionary] = []
	if nothing:
		things.append({"key": "", "title": nothing, "group": ""})
	var all := BagItem.all()
	for one in all:
		things.append({"key": one, "title": all[one].name, "group": "", "icon": all[one].icon})
	return _pick_into(things, target, key)


func _pick_into(things: Array[Dictionary], target: Resource, key: String) -> OptionButton:
	return picker(things, target.get(key), func(to: String) -> void:
		remember()
		target.set(key, to)
		# What belongs to it may be shown or hidden.
		changed(true))


static func dot(color: Color) -> Texture2D:
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	fade.set_offset(0, 0.85)
	fade.set_offset(1, 0.95)
	var made := GradientTexture2D.new()
	made.gradient = fade
	made.width = 16
	made.height = 16
	made.fill = GradientTexture2D.FILL_RADIAL
	made.fill_from = Vector2(0.5, 0.5)
	made.fill_to = Vector2(0.5, 0.0)
	return made


## One number in percent for each kind of damage. usual: the share of those that are not written down.
func shares_box(parent: Control, target: Resource, key: String, usual: float, most: float) -> void:
	var row := flow(parent)
	row.add_theme_constant_override("h_separation", roundi(12 * unit))
	for kind: String in damage_kinds():
		var one := HBoxContainer.new()
		row.add_child(one)
		var face := TextureRect.new()
		face.texture = dot(damage_kinds()[kind])
		face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		one.add_child(face)
		one.add_child(caption(BattleLists.damage_name(kind)))
		var now: float = target.get(key).get(kind, usual)
		var box := number_box(now * 100.0, 0, most * 100.0, 5, func(to: float) -> void:
			remember()
			var shares: Dictionary = target.get(key).duplicate()
			if is_equal_approx(to / 100.0, usual):
				shares.erase(kind)
			else:
				shares[kind] = snappedf(to / 100.0, 0.01)
			target.set(key, shares)
			changed())
		one.add_child(box)
		one.add_child(caption("%"))


## One button for each effect that cannot be given.
func immune_box(parent: Control, target: Resource, key := "immune") -> void:
	var row := flow(parent)
	var all := EffectDef.all()
	if all.is_empty():
		label(row, "There are no effects yet; they are made in the Effects tab of the Items screen.", "dim")
	for one in all:
		var item := Button.new()
		item.text = all[one].name
		item.icon = all[one].icon
		item.add_theme_constant_override("icon_max_width", roundi(18 * unit))
		plain_icon(item)
		item.toggle_mode = true
		item.button_pressed = target.get(key).has(one)
		item.toggled.connect(func(on: bool) -> void:
			remember()
			var list := PackedStringArray(target.get(key))
			if on:
				list.append(one)
			else:
				list.remove_at(list.find(one))
			target.set(key, list)
			changed())
		row.add_child(item)


# --- Powers -------------------------------------------------------------------


## "When it hits, 25%: Burning". whens: keys of BattleLists.MOMENTS that make sense; empty: it is always at the same moment.
func powers_box(parent: Control, powers: Array[Resource], whens: Array, for_enemy: bool, add_text := "+ Power") -> void:
	for power: FightPower in powers:
		if power:
			_power_card(parent, powers, power, whens, for_enemy)
	var row := HFlowContainer.new()
	parent.add_child(row)
	var fresh_one := func() -> FightPower:
		var made := FightPower.new()
		if whens:
			made.when = whens[0]
		made.effect = EffectDef.all().keys()[0] if EffectDef.all() else ""
		return made
	button(row, add_text, func() -> void:
		remember()
		powers.append(fresh_one.call())
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if whens.is_empty():
		return
	starts_menu(row, "Or one of these ▾", BattleLists.POWER_STARTS, func(key: String) -> bool: return _offers_start(key, whens, for_enemy), func(key: String) -> void:
		remember()
		var made := EnemyLists.begin(FightPower.new(), BattleLists.POWER_STARTS, key) as FightPower
		if made.enemy == "" and made.action() in [FightPower.Does.SUMMON, FightPower.Does.TURN]:
			made.enemy = _smaller_one()
		powers.append(made)
		changed(true))


## Can an item, or an enemy, have the power that begins like this?
func _offers_start(key: String, whens: Array, for_enemy: bool) -> bool:
	var values: Dictionary = MadeLists.record(BattleLists.POWER_STARTS, key).get("values", {})
	return values.get("when", "hits") in whens and values.get("does", "effect") in BattleLists.offered(BattleLists.ACTIONS, "enemies" if for_enemy else "items")


## An enemy with less health than the one that is edited: a good guess for helpers.
func _smaller_one() -> String:
	var all := EnemyDef.all()
	var result := ""
	for key: String in all:
		if all[key] != def and (result == "" or all[key].health < all[result].health):
			result = key
	return result


## A menu with the records of a list of starts. wanted: func(key) -> bool, picked: func(key)
func starts_menu(parent: Control, text: String, list: Dictionary, wanted: Callable, picked: Callable) -> void:
	var menu := MenuButton.new()
	menu.text = text
	menu.flat = false
	menu.tooltip_text = "These are in the list \"%s\" of the Definitions; you can add your own." % list["title"]
	parent.add_child(menu)
	var popup := menu.get_popup()
	var found: Array[String] = []
	for key: String in MadeLists.records(list):
		if not wanted.is_valid() or wanted.call(key):
			found.append(key)
			var about: Variant = MadeLists.value(list, key, "about")
			popup.add_item(MadeLists.title(list, key))
			popup.set_item_tooltip(-1, about if about else "")
	popup.add_separator()
	popup.add_item("Change this list...")
	popup.index_pressed.connect(func(at: int) -> void:
		if at < found.size():
			picked.call(found[at])
		elif at > found.size():
			open_definitions(list["file"]))


## Asks for a name and writes the thing into a list of starts, from where new ones can begin.
func keep_as_start(thing: Resource, list: Dictionary, title: String) -> void:
	ask_name(title, "New ones can then begin like this one.", func(name_now: String, about: String) -> void: write_start(thing, list, name_now, about))


## The same for a list whose records are not only values of a thing.
func ask_name(title: String, words: String, named: Callable) -> void:
	var ask := ConfirmationDialog.new()
	ask.title = "Keep as a start"
	ask.ok_button_text = "Keep"
	var box := VBoxContainer.new()
	ask.add_child(box)
	label(box, words + " An own name adds one; a name that is there already is replaced.")
	var name_edit := LineEdit.new()
	name_edit.text = title
	name_edit.placeholder_text = "Its name"
	box.add_child(name_edit)
	var about := LineEdit.new()
	about.placeholder_text = "Explanation (may stay empty)"
	box.add_child(about)
	ask.register_text_enter(name_edit)
	add_child(ask)
	ask.confirmed.connect(func() -> void: named.call(name_edit.text, about.text))
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free())
	ask.popup_centered(Vector2i(roundi(380 * unit), 0))
	name_edit.grab_focus()
	name_edit.select_all()


func write_start(thing: Resource, list: Dictionary, title: String, about := "") -> void:
	write_record(list, title, {"values": EnemyLists.values_of(thing)}, about)


## Adds a record to a list, or changes the one that has this name already. Returns its key.
func write_record(list: Dictionary, title: String, settings: Dictionary, about := "") -> String:
	title = title.strip_edges()
	if title == "":
		return ""
	var window := _boxes()
	window.source = source()
	var kept := window.own_list(list)
	var key := plain(title) if plain(title) else "start"
	for each: String in kept.records:
		if kept.records[each].get("name", "") == title:
			key = each
	var record: Dictionary = kept.records.get(key, {}).duplicate()
	record.merge({"name": title}, true)
	record.merge(settings, true)
	if about:
		record["about"] = about
	kept.records[key] = record
	window._save(kept)
	if def:
		changed(true)
	return key


## Picks a record out of those that are offered to items or enemies; the one chosen now is always there.
func offered_picker(list: Dictionary, now: String, keys: Array, about_player: bool, picked: Callable) -> OptionButton:
	const CHANGE := "+change"
	var things: Array[Dictionary] = []
	for key: String in MadeLists.records(list):
		if key in keys or key == now:
			var text := BattleLists.words(list, key, about_player)
			if list["file"] == BattleLists.MOMENTS["file"]:
				text = text.capitalize() if MadeLists.value(list, key, "on") == FightPower.When.EVERY else "When " + text
			elif list["file"] == BattleLists.TARGETS["file"]:
				text = "to " + text
			things.append({"key": key, "title": text, "group": ""})
	things.append({"key": CHANGE, "title": "Change this list...", "group": " "})
	var made := picker(things, now, func(key: String) -> void:
		if key == CHANGE:
			open_definitions(list["file"], now)
			changed(true)
		else:
			picked.call(key))
	made.size_flags_horizontal = Control.SIZE_FILL
	made.custom_minimum_size.x = 170 * unit
	return made


func _power_card(parent: Control, powers: Array[Resource], power: FightPower, whens: Array, for_enemy: bool) -> void:
	var to := "enemies" if for_enemy else "items"
	var put := func(key: String, value: String) -> void:
		remember()
		power.set(key, value)
		changed(true)
	var box := card(parent)
	var head := HBoxContainer.new()
	box.add_child(head)
	var first := flow(head)
	if whens:
		first.add_child(offered_picker(BattleLists.MOMENTS, power.when, whens, not for_enemy, func(key: String) -> void: put.call("when", key)))
		if power.on() == FightPower.When.EVERY:
			first.add_child(number(power, "seconds", 0.1, 600, 0.1, "every", "s"))
		percent_row(first, power, "chance", "", "% of the time", "", 0)
	first.add_child(offered_picker(BattleLists.ACTIONS, power.does, BattleLists.offered(BattleLists.ACTIONS, to), not for_enemy, func(key: String) -> void: put.call("does", key)))
	var tools := HBoxContainer.new()
	tools.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(tools)
	var at := powers.find(power)
	if at > 0:
		button(tools, "▲", func() -> void:
			remember()
			powers.remove_at(at)
			powers.insert(at - 1, power)
			changed(true), "Before the one above")
	button(tools, "⧉", func() -> void:
		remember()
		powers.insert(at + 1, power.duplicate(true))
		changed(true), "Another one like this")
	if whens:
		button(tools, "☆", func() -> void: keep_as_start(power, BattleLists.POWER_STARTS, power.what()), "Keep as a start: new powers can begin like this one")
	button(tools, "×", func() -> void:
		remember()
		powers.erase(power)
		changed(true), "Remove")
	var second := flow(box)
	second.add_theme_constant_override("h_separation", roundi(10 * unit))
	var Does := FightPower.Does
	var does := power.action()
	match does:
		Does.EFFECT:
			second.add_child(effect_picker(power, "effect", ""))
		Does.SUMMON, Does.TURN:
			second.add_child(enemy_picker(power, "enemy"))
			if does == Does.SUMMON:
				second.add_child(number(power, "count", 1, 24, 1, "How many"))
				second.add_child(number(power, "most", 1, 40, 1, "Not more than", "at once"))
		Does.HEAL:
			second.add_child(number(power, "amount", 0, 1000, 1, "Health"))
		Does.BLAST, Does.SHOTS, Does.CHAIN:
			second.add_child(number(power, "amount", 0, 1000, 1, "Damage"))
	if does == Does.EFFECT or does == Does.HEAL and for_enemy:
		var offers := BattleLists.offered(BattleLists.TARGETS, to)
		second.add_child(offered_picker(BattleLists.TARGETS, power.to, offers, not for_enemy, func(key: String) -> void: put.call("to", key)))
	if does in [Does.BLAST, Does.SHOTS, Does.CHAIN]:
		second.add_child(kind_picker(power, "kind"))
		second.add_child(effect_picker(power, "effect"))
	if does == Does.CHAIN:
		second.add_child(number(power, "count", 1, 24, 1, "Jumps", "times"))
	if power.has_radius():
		second.add_child(number(power, "radius", 10, 1000, 5, "Within", "px"))
	if does == Does.BLAST:
		second.add_child(number(power, "push", 0, 500, 5, "Pushes", "px"))
		second.add_child(number(power, "wait", 0, 10, 0.1, "Shown", "s before"))
	if does == Does.SHOTS:
		second.add_child(number(power, "count", 1, 24, 1, "Shots"))
		second.add_child(number(power, "angle", 0, 360, 5, "Spread", "°"))
		second.add_child(number(power, "speed", 20, 2000, 10, "Speed", "px/s"))
		second.add_child(number(power, "reach", 20, 4000, 10, "Flies", "px"))
		second.add_child(number(power, "size", 2, 60, 1, "Half width", "px"))
		second.add_child(number(power, "turns", 0, 720, 10, "Turns to them", "°/s"))
		picture_of(second, power, "picture", "The shot", 36)
	if does == Does.CHANGE:
		if power.change:
			var list: Array[ValueChange] = [power.change]
			if values.is_empty():
				read_values()
			_change_row(second, list, 0)
			# Its "×" would only empty this list.
			second.get_child(-1).get_child(-1).queue_free()
		else:
			button(second, "Choose a value", func() -> void:
				remember()
				power.change = ValueChange.new()
				changed(true))
	if does == Does.SAY or power.text:
		var words_edit := line(power, "text", "What the player reads")
		words_edit.custom_minimum_size.x = 220 * unit
		second.add_child(words_edit)
	if whens:
		var third := flow(box)
		third.add_theme_constant_override("h_separation", roundi(10 * unit))
		percent_row(third, power, "below", "Only below", "% health", "100%: always", 0)
		if power.on() != FightPower.When.EVERY:
			third.add_child(number(power, "rest", 0, 600, 0.5, "Not again for", "s"))
		if does != Does.SAY and power.text == "":
			button(third, "+ Text", func() -> void:
				remember()
				power.text = "..."
				changed(true), "The player reads something when it happens")
		if power.sound:
			sound_of(third, power, "sound")
		else:
			button(third, "+ Sound", func() -> void:
				_open["sound of power"] = power
				changed(true))
			if _open.get("sound of power") == power:
				third.get_child(-1).queue_free()
				sound_of(third, power, "sound")
		if MadeLists.form_of(power).fields:
			form(box, power, {})
		var words := label(box, power.words("it" if for_enemy else "you"), "dim")
		words.set_meta("power", power)


## The sentences below the powers, after a number was changed.
func fresh_power_words(under: Node, for_enemy: bool) -> void:
	for words: Label in under.find_children("*", "Label", true, false):
		if words.has_meta("power"):
			words.text = words.get_meta("power").words("it" if for_enemy else "you")


# --- What the player wears ----------------------------------------------------


## {"Weapon": 1, "Ring": 2}
func slots() -> Dictionary:
	var more: Variant = plain_numbers.get("more_places")
	return ItemLists.places(more if more is Dictionary else {})


## ["Weapon", "Helmet", "Ring", "Ring"]
func outfit_places() -> PackedStringArray:
	var result := PackedStringArray()
	for slot: String in slots():
		for i in int(slots()[slot]):
			result.append(slot)
	return result


## One entry for each place; those whose item is gone become empty.
func fit_outfit(items: Dictionary) -> void:
	var places := outfit_places()
	outfit.resize(places.size())
	for i in places.size():
		if not items.has(outfit[i]) or items[outfit[i]].slot != places[i]:
			outfit[i] = ""


## A pick list for each place. picked: called after something was put on.
func fill_outfit(row: Control, items: Dictionary, picked: Callable) -> void:
	clear(row)
	var places := outfit_places()
	for i in places.size():
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		row.add_child(column)
		label(column, MadeLists.title(ItemLists.PLACES, places[i]), "dim").custom_minimum_size.x = 0
		var things: Array[Dictionary] = [{"key": "", "title": "Nothing", "group": ""}]
		var mine := items.keys().filter(func(key: String) -> bool: return items[key].use == GearItem.Use.WORN and items[key].slot == places[i])
		mine.sort_custom(func(a: String, b: String) -> bool: return items[a].price < items[b].price)
		for key: String in mine:
			things.append({"key": key, "title": items[key].name, "group": "", "icon": items[key].icon})
		var made := picker(things, outfit[i], func(key: String) -> void:
			outfit[i] = key
			picked.call())
		made.custom_minimum_size.x = 104 * unit
		column.add_child(made)


func outfit_items(items: Dictionary) -> Array[GearItem]:
	var result: Array[GearItem] = []
	for key in outfit:
		if key and items.has(key):
			result.append(items[key])
	return result
