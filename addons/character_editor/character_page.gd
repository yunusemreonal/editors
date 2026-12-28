@tool
extends "day_screen.gd"
## The "Characters" page: who they are, their day, what they think of gifts, and what grows between them and the player.
## Every character is one file in res://characters/; changes are saved right away.

const Source = preload("character_source.gd")

## Shows the page that makes new ones.
var open_maker := Callable()
var _voice: AudioStreamPlayer
var _gift_form: VBoxContainer
var _friend_form: VBoxContainer
var _found: VBoxContainer
## Taste, item... whose text gets the cursor after the form is built again.
var _focus_words := -1


func source() -> DefinitionSource:
	return Source.new()


func definitions_tab() -> String:
	return {"Day": "ways_to_be", "Gifts": "tastes", "Friendship": "friend_levels"}.get(str(pages.get_current_tab_control().name), "character_kinds")


func thing_name() -> String:
	return "character"


func groups() -> Dictionary:
	return CharacterLists.KINDS


func group_of(thing: Resource) -> String:
	return thing.kind


func list_icon(thing: Resource) -> Texture2D:
	return thing.face(CharacterLists.usual_mood())


func make_new(title: String) -> Resource:
	var made := CharacterDef.new()
	made.name = title
	made.color = Color.from_hsv(fmod(keys().size() * 0.381 + 0.1, 1.0), 0.45, 0.92)
	return made


func _delete_note(_key: String) -> String:
	return "The lines it says in conversations stay, without a name and a picture."


func build_more(above: Container) -> void:
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	button(above, "New one from a pattern...", func() -> void: open_maker.call())
	_build_day()
	_gift_form = _tab("Gifts")
	_friend_form = _tab("Friendship")
	# What is wrong stands under all tabs.
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.get_parent().add_child(box)
	pages.reparent(box, false)
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_found = VBoxContainer.new()
	_found.add_theme_constant_override("separation", 0)
	box.add_child(_found)


func _tab(title: String) -> VBoxContainer:
	var column := _column(pages, 300)
	column.get_parent().name = title
	return column


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_values()
	_read_places()
	super()


## Built when it is looked at the first time and again after every change that needs it.
func _show_selected() -> void:
	super()
	_build_day_form()
	_build_gifts()
	_build_friendship()


func _on_changed(rebuild: bool) -> void:
	super(rebuild)
	if not rebuild:
		_build_friendship()


func _show_facts() -> void:
	super()
	_warnings.hide()
	clear(_found)
	var found := problems(def) if def else ([] as Array[Array])
	for problem in found.slice(0, 3):
		var item := button(_found, "⚠ " + problem[0], func() -> void: show_tab(problem[1]), "Click to go there")
		item.flat = true
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.clip_text = true
		item.modulate = Color(1, 0.8, 0.4)
	if found.size() > 3:
		label(_found, "and %d more" % (found.size() - 3), "warning")


func show_tab(title: String) -> void:
	for i in pages.get_tab_count():
		if pages.get_tab_control(i).name == title:
			pages.current_tab = i


# --- Who ----------------------------------------------------------------------


func build_form(box: VBoxContainer) -> void:
	form(box, def, {
		"look": ["Name and figure", _name_rows],
		"kind": ["Kind", func(parent: Control, title: String) -> void: record_row(parent, title, def, "kind", CharacterLists.KINDS, "(no kind)")],
		"color": ["Color", func(parent: Control, title: String) -> void: color_row(parent, title, def)],
		"faces": ["Faces", _face_rows],
		"voice": ["Voice", _voice_rows],
		"window": ["Look of the window", func(parent: Control, title: String) -> void: record_row(parent, title, def, "look", TalkLists.LOOKS, "The usual one", "When it speaks. The looks are changed in Talks > Definitions.")],
		"clothes": ["Other clothes", _clothes_rows],
		"speed": ["Walks", func(parent: Control, title: String) -> void: number_row(parent, title, def, "walk_speed", 0, 1000, 5, "pixels a second", "0: as fast as the others")],
		"birthday": ["Birthday", _birthday_row],
		"relations": ["Family and friends", _relation_rows],
	})


func _name_rows(parent: Control, _title: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var slot := picture_slot("body", 96.0)
	slot.tooltip_text = "The whole figure, as it walks around.\n" + slot.tooltip_text
	row.add_child(slot)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	column.add_child(line(def, "name", "Name, as the player sees it"))
	column.add_child(area(def, "about", "About this character: for you, or for a window of your game", 60))


func _face_rows(parent: Control, title: String) -> void:
	label(parent, title, "title")
	var faces := HFlowContainer.new()
	faces.add_theme_constant_override("h_separation", roundi(8 * unit))
	parent.add_child(faces)
	var moods := MadeLists.records(CharacterLists.MOODS).keys()
	for mood: String in def.faces:
		if mood not in moods:
			moods.append(mood)
	for mood: String in moods:
		_face(faces, mood)
	button(parent, "Change the moods...", func() -> void: open_definitions("moods"), "One picture for each mood; a line of a conversation picks its mood").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _face(parent: Control, mood: String) -> void:
	var column := VBoxContainer.new()
	parent.add_child(column)
	column.add_child(_picture_button(def.faces.get(mood), 76.0, "%s %s" % [def.name, mood], func(picture: Texture2D) -> void:
		remember()
		if picture:
			def.faces[mood] = picture
		else:
			def.faces.erase(mood)
		changed(true)))
	if MadeLists.has(CharacterLists.MOODS, mood):
		var words := caption(MadeLists.title(CharacterLists.MOODS, mood))
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(words)
	else:
		button(column, "+ " + mood, func() -> void:
			var window := _boxes()
			window.source = source()
			window.own_list(CharacterLists.MOODS).records[mood] = {"name": mood.capitalize()}
			ResourceSaver.save(MadeLists.file("moods"), MadeLists.path_of("moods"))
			refresh(), "This mood is not in the list yet: add it")


## A box for a picture that is no property of a resource. put: gets the picture, or null.
func _picture_button(now: Texture2D, side: float, title: String, put: Callable) -> Button:
	var made := Button.new()
	made.custom_minimum_size = Vector2(side, side) * unit
	made.icon = now
	made.expand_icon = true
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.text = "" if now else "+"
	made.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	plain_icon(made)
	made.pressed.connect(func() -> void:
		var stand_in := IconTarget.new()
		stand_in.name = title
		stand_in.icon = now
		make_picture_for(stand_in, func() -> void: put.call(stand_in.icon)))
	made.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			put.call(null))
	made.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: put.call(dropped_picture(data)))
	return made


func _voice_rows(parent: Control, title: String) -> void:
	file_row(parent, title, def, "voice", "sound", "A very short sound, heard again and again while the words appear")
	var row := HBoxContainer.new()
	row.add_child(number(def, "voice_pitch", 0.3, 3.0, 0.05))
	button(row, "▶ Listen", _listen).disabled = def.voice == null
	titled(parent, "Height of the voice", row)


func _listen() -> void:
	_voice.stream = def.voice
	for i in 6:
		_voice.pitch_scale = def.voice_pitch * randf_range(0.94, 1.06)
		_voice.play()
		await get_tree().create_timer(0.07).timeout


func _clothes_rows(parent: Control, title: String) -> void:
	var flow := HFlowContainer.new()
	for key: String in MadeLists.records(CharacterLists.OUTFITS):
		var column := VBoxContainer.new()
		flow.add_child(column)
		column.add_child(_picture_button(def.bodies.get(key), 62.0, "%s %s" % [def.name, key], func(picture: Texture2D) -> void:
			remember()
			if picture:
				def.bodies[key] = picture
			else:
				def.bodies.erase(key)
			changed(true)))
		var words := caption(MadeLists.title(CharacterLists.OUTFITS, key))
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(words)
	button(flow, "...", func() -> void: open_definitions("outfits"), "Change this list")
	titled(parent, title, flow).get_child(0).tooltip_text = "The figure in winter, at a festival... A plan of the day can ask for one."


func _birthday_row(parent: Control, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_child(record_picker(CalendarLists.SEASONS, def.birthday_season, func(to: String) -> void:
		remember()
		def.birthday_season = to
		def.birthday_day = maxi(def.birthday_day, 1) if to else 0
		changed(true), "(none)"))
	if def.birthday_season:
		row.add_child(number(def, "birthday_day", 1, int(MadeLists.value(CalendarLists.SEASONS, def.birthday_season, "days")), 1, "day"))
	titled(parent, title, row).get_child(0).tooltip_text = "Gifts count more on this day (gift_birthday in the numbers)."


func _relation_rows(parent: Control, title: String) -> void:
	var column := VBoxContainer.new()
	for other: String in def.relations.keys():
		var row := HBoxContainer.new()
		column.add_child(row)
		var who: CharacterDef = read(other)
		row.add_child(caption(who.name if who else other + " (missing)", 80))
		row.add_child(record_picker(CharacterLists.RELATIONS, def.relations[other], func(to: String) -> void: relate(other, to)))
		button(row, "×", func() -> void: relate(other, ""), "Remove")
	var more: Array[Dictionary] = [{"key": "", "title": "+ Add...", "group": ""}]
	for key in keys():
		if key != def.id() and not def.relations.has(key):
			more.append({"key": key, "title": read(key).name, "group": "", "icon": list_icon(read(key))})
	var add_one := picker(more, "", func(key: String) -> void:
		if key and MadeLists.records(CharacterLists.RELATIONS):
			relate(key, MadeLists.records(CharacterLists.RELATIONS).keys()[0]))
	add_one.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(add_one)
	titled(parent, title, column)


## Also writes the other side; "" ends it for both.
func relate(other: String, to: String) -> void:
	remember()
	var who: CharacterDef = read(other)
	if to:
		def.relations[other] = to
	else:
		def.relations.erase(other)
	if who:
		var back := str(MadeLists.value(CharacterLists.RELATIONS, to, "back")) if to else ""
		if back:
			who.relations[def.id()] = back
		else:
			who.relations.erase(def.id())
		save(who)
	changed(true)


func build_facts(box: VBoxContainer) -> void:
	label(box, def.name, "title").add_theme_font_size_override("font_size", roundi(20 * unit))
	var today := look.today()
	for feeling: String in def.feelings:
		var points: float = ValueList.find(def.feelings[feeling], values).get("start", 0)
		var level := CharacterLists.level_at(points, feeling)
		label(box, "%s at the start: %s%s" % [MadeLists.title(CharacterLists.FEELINGS, feeling), ValueList.short(points), " (%s)" % MadeLists.title(CharacterLists.LEVELS, level) if level else ""])
	if def.has_birthday(today):
		label(box, "It has its birthday on the chosen day.")
	if def.plans:
		label(box, "%s, day %d" % [MadeLists.title(CalendarLists.WEEKDAYS, today["weekday"]), look.day], "title")
		look.values = values
		look.chosen = {}
		var its := look.plan_of(def)
		if its:
			label(box, "\"%s\"" % its.name, "dim")
			for stop in its.stops:
				label(box, "%s  %s%s" % [DayStop.time_text(stop.at), stop.place.get_file().capitalize(), ", " + stop.words() if stop.words() else ""])
		else:
			label(box, "No plan fits; it is nowhere.", "warning")
	var loved := PackedStringArray()
	for item: String in def.gifts:
		var name := MadeLists.title(ItemLists.KINDS, item.trim_prefix(CharacterDef.KIND)) if item.begins_with(CharacterDef.KIND) else BagItem.read(item).name if BagItem.read(item) else item
		loved.append("%s: %s" % [MadeLists.title(CharacterLists.TASTES, def.gifts[item]), name])
	if loved:
		label(box, "Gifts", "title")
		loved.sort()
		label(box, "\n".join(loved))
	var talks := MadeLists.things_in(ValueList.TALKS)
	var had := talks.values().filter(func(talk: Resource) -> bool: return talk.who == def.id())
	label(box, "Conversations", "title")
	label(box, "\n".join(PackedStringArray(had.map(func(talk: Resource) -> String: return talk.name))) if had else "None yet: Talks screen.", "" if had else "dim")


func table_columns() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"key": "name", "title": "Name", "type": "text"},
		{"key": "kind", "title": "Kind", "type": "choice", "list": CharacterLists.KINDS},
		{"key": "voice_pitch", "title": "Voice", "type": "number"},
		{"key": "walk_speed", "title": "Walks", "type": "number"},
		{"key": "birthday_season", "title": "Birthday in", "type": "choice", "list": CalendarLists.SEASONS},
		{"key": "birthday_day", "title": "on day", "type": "whole"},
		{"key": "look", "title": "Window", "type": "choice", "list": TalkLists.LOOKS},
		{"key": "plans", "title": "Plans", "type": "whole", "fixed": true, "get": func(who: Resource) -> int: return who.plans.size()},
		{"key": "talks", "title": "Conversations", "type": "whole", "fixed": true, "get": func(who: Resource) -> int:
			return MadeLists.things_in(ValueList.TALKS).values().filter(func(talk: Resource) -> bool: return talk.who == who.id()).size()},
	]
	for feeling: String in MadeLists.records(CharacterLists.FEELINGS):
		result.append({"key": "feeling:" + feeling, "title": MadeLists.title(CharacterLists.FEELINGS, feeling) + " in", "type": "text",
			"get": func(who: Resource) -> String: return who.feelings.get(feeling, ""),
			"set": func(who: Resource, to: Variant) -> void:
				if to:
					who.feelings[feeling] = str(to)
				else:
					who.feelings.erase(feeling)})
	return result


# --- Gifts --------------------------------------------------------------------


func _build_gifts() -> void:
	clear(_gift_form)
	if def == null:
		return
	label(_gift_form, "What does %s think of it?" % def.name, "title")
	var items := BagItem.all()
	var tastes := MadeLists.records(CharacterLists.TASTES).keys()
	var grid := GridContainer.new()
	grid.columns = 2 + tastes.size()
	_gift_form.add_child(grid)
	for title: String in ["", ""] + tastes.map(func(key: String) -> String: return MadeLists.title(CharacterLists.TASTES, key)):
		var head := caption(title)
		head.modulate.a = 0.65
		grid.add_child(head)
	for kind: String in MadeLists.records(ItemLists.KINDS).keys() + [""]:
		var inside := items.keys().filter(func(key: String) -> bool: return items[key].kind == kind or kind == "" and not MadeLists.has(ItemLists.KINDS, items[key].kind))
		if inside.is_empty() and not def.gifts.has(CharacterDef.KIND + kind):
			continue
		if kind:
			_taste_row(grid, CharacterDef.KIND + kind, "All " + MadeLists.title(ItemLists.KINDS, kind).to_lower(), record_mark(ItemLists.KINDS, kind), TITLE_COLOR)
		for key: String in inside:
			_taste_row(grid, key, items[key].name, items[key].icon, Color.WHITE)
	for item: String in def.gifts:
		if not item.begins_with(CharacterDef.KIND) and not items.has(item):
			_taste_row(grid, item, item + " (missing)", null, Color(1, 0.8, 0.4))
	var row := HBoxContainer.new()
	_gift_form.add_child(row)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "New item"
	name_edit.custom_minimum_size.x = 160 * unit
	name_edit.text_submitted.connect(func(text: String) -> void: add_item(text))
	row.add_child(name_edit)
	button(row, "Add", func() -> void: add_item(name_edit.text))
	label(_gift_form, "Points for a gift", "title")
	var points := HFlowContainer.new()
	_gift_form.add_child(points)
	for taste: String in tastes:
		points.add_child(caption("%s %s   " % [MadeLists.title(CharacterLists.TASTES, taste), ValueList.short(taste_points(taste))]))
	button(points, "Change...", func() -> void: open_definitions("tastes"), "The same for everybody: tastes, their points and moods")
	label(_gift_form, "What it says to a gift", "title")
	label(_gift_form, "More than one for the same taste: one of them by chance. Words for one item come before the others.", "dim")
	for i in def.reactions.size():
		if def.reactions[i]:
			_words_row(i)
	button(_gift_form, "+ Words", func() -> void:
		remember()
		var made := GiftWords.new()
		var used: Array = def.reactions.map(func(words: Resource) -> String: return words.taste)
		var free := tastes.filter(func(taste: String) -> bool: return taste not in used)
		made.taste = free[0] if free else tastes[0]
		made.mood = MadeLists.value(CharacterLists.TASTES, made.taste, "mood")
		def.reactions.append(made)
		_focus_words = def.reactions.size() - 1
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## The picture, the name, and one circle for each taste. A hollow one: so by its kind, or by nobody's choice.
func _taste_row(grid: GridContainer, key: String, title: String, icon: Texture2D, color: Color) -> void:
	var picture := TextureRect.new()
	picture.texture = icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(28, 28) * unit
	grid.add_child(picture)
	var words := caption(title, 130)
	words.modulate = color
	grid.add_child(words)
	var now: String = def.gifts.get(key, "") if key.begins_with(CharacterDef.KIND) else def.taste(key)
	for taste: String in MadeLists.records(CharacterLists.TASTES):
		var chosen: bool = def.gifts.get(key, "") == taste
		var choice := button(grid, "●" if chosen else "◌" if now == taste else "○", func() -> void: set_taste(key, "" if chosen else taste),
			MadeLists.title(CharacterLists.TASTES, taste) + (": click again to take it away" if chosen else ""))
		choice.flat = true
		if now == taste:
			choice.add_theme_color_override("font_color", MadeLists.value(CharacterLists.TASTES, taste, "color"))


## taste "": nothing special.
func set_taste(item: String, taste: String) -> void:
	remember()
	if taste:
		def.gifts[item] = taste
	else:
		def.gifts.erase(item)
	changed(true)


func taste_points(taste: String) -> float:
	return CharacterLists.number_of(CharacterLists.TASTES, taste, "value", "points", func(key: String) -> Variant: return Store.start_value(key))


func add_item(title: String) -> String:
	title = title.strip_edges()
	if plain(title) == "":
		return ""
	DirAccess.make_dir_recursive_absolute(BagItem.FOLDER)
	var key := plain(title)
	var number := 2
	while FileAccess.file_exists(BagItem.FOLDER + key + ".tres"):
		key = "%s_%d" % [plain(title), number]
		number += 1
	var made: BagItem = fresh(BagItem.new())
	made.name = title
	ResourceSaver.save(made, BagItem.FOLDER + key + ".tres")
	made.take_over_path(BagItem.FOLDER + key + ".tres")
	scan()
	read_values()
	_build_gifts.call_deferred()
	return key


func _words_row(at: int) -> void:
	var words: GiftWords = def.reactions[at]
	var row := HFlowContainer.new()
	_gift_form.add_child(row)
	row.add_child(_short_picker(CharacterLists.TASTES, words.taste, func(to: String) -> void:
		remember()
		words.taste = to
		changed(true)))
	var things: Array[Dictionary] = [{"key": "", "title": "anything", "group": ""}]
	var items := BagItem.all()
	for key in items:
		things.append({"key": key, "title": items[key].name, "group": "Only for", "icon": items[key].icon})
	var item := picker(things, words.item, func(to: String) -> void:
		remember()
		words.item = to
		changed(true))
	item.size_flags_horizontal = Control.SIZE_FILL
	item.fit_to_longest_item = false
	row.add_child(item)
	row.add_child(mood_picker(words, "mood", def))
	var edit := line(words, "text", str(MadeLists.value(CharacterLists.TASTES, words.taste, "words")))
	edit.custom_minimum_size.x = 180 * unit
	row.add_child(edit)
	if _focus_words == at:
		_focus_words = -1
		edit.grab_focus.call_deferred()
	var birthday := CheckBox.new()
	birthday.text = "birthday"
	birthday.tooltip_text = "Only on its birthday"
	birthday.button_pressed = words.birthday
	birthday.toggled.connect(func(on: bool) -> void:
		remember()
		words.birthday = on
		changed())
	row.add_child(birthday)
	button(row, "×", func() -> void:
		remember()
		def.reactions.remove_at(at)
		changed(true), "Remove")


# --- Friendship ---------------------------------------------------------------


func _build_friendship() -> void:
	clear(_friend_form)
	if def == null:
		return
	for feeling: String in MadeLists.records(CharacterLists.FEELINGS):
		_feeling_rows(feeling)
	var row := HFlowContainer.new()
	_friend_form.add_child(row)
	button(row, "Levels...", func() -> void: open_definitions("friend_levels"), "Names, points, and what a level brings")
	button(row, "What is counted...", func() -> void: open_definitions("feelings"), "Friendship, love, trust, fear...")
	button(row, "Numbers...", func() -> void: open_definitions("numbers"), "Points for talking and gifts")


func _feeling_rows(feeling: String) -> void:
	label(_friend_form, MadeLists.title(CharacterLists.FEELINGS, feeling), "title")
	var row := HFlowContainer.new()
	_friend_form.add_child(row)
	var numbers: Array[Dictionary] = [{"key": "", "title": "Not counted", "group": ""}]
	for value in values:
		if value["kind"] == "number" and not value["key"].contains(":"):
			numbers.append(value)
	row.add_child(caption("Counted in"))
	var pick := picker(numbers, def.feelings.get(feeling, ""), func(key: String) -> void:
		remember()
		if key:
			def.feelings[feeling] = key
		else:
			def.feelings.erase(feeling)
		changed(true))
	pick.custom_minimum_size.x = 220 * unit
	row.add_child(pick)
	if not def.feelings.get(feeling):
		button(row, "Make %s_%s" % [feeling, def.id()], make_feeling.bind(feeling), "Adds the variable to game/values.gd")
		return
	var order := CharacterLists.levels(feeling)
	var opened := opened_by(feeling)
	for i in order.size():
		var from: float = MadeLists.value(CharacterLists.LEVELS, order[i], "from")
		var to: float = MadeLists.value(CharacterLists.LEVELS, order[i + 1], "from") if i + 1 < order.size() else INF
		label(_friend_form, "%s   %s" % [ValueList.short(from), MadeLists.title(CharacterLists.LEVELS, order[i])]).add_theme_color_override("font_color", MadeLists.value(CharacterLists.LEVELS, order[i], "color"))
		var any := false
		for thing: Array in opened:
			if thing[0] >= from and thing[0] < to:
				any = true
				label(_friend_form, "      %s:  %s" % [ValueList.short(thing[0]), thing[1]])
		if not any and i > 0:
			label(_friend_form, "      nothing new", "dim")
	var talking := _feeling_number(feeling, "talk_value", "talk")
	label(_friend_form, "First conversation of the day: %s.   Gifts a day: %s.   Most: %s." % [_signed(talking), Store.start_value("gifts_per_day"), ValueList.short(_feeling_number(feeling, "most_value", "most"))], "dim")
	if order:
		label(_friend_form, _how_long(feeling, order[-1], talking), "dim")


static func _signed(number: float) -> String:
	return ("+" if number >= 0.0 else "") + ValueList.short(number)


func _feeling_number(feeling: String, value: String, number_key: String) -> float:
	return CharacterLists.number_of(CharacterLists.FEELINGS, feeling, value, number_key, func(key: String) -> Variant: return Store.start_value(key))


func make_feeling(feeling: String) -> void:
	var key := add_value("%s_%s" % [feeling, def.id()], 0)
	if key:
		remember()
		def.feelings[feeling] = key
		changed(true)


func make_friendship() -> void:
	make_feeling(CharacterDef.FRIENDSHIP)


## Conversations and plans that ask for at least so many points: [points, name]
func opened_by(feeling: String) -> Array[Array]:
	var result: Array[Array] = []
	var ask := func(checks: Array, title: String) -> void:
		for check: ValueCheck in checks:
			if check and check.value == def.feelings.get(feeling) and check.than == "" and check.how() in ["least", "more", "between"]:
				result.append([check.amount, title])
			elif check and check.value == "level:" + def.id() and not check.is_not() and MadeLists.value(CharacterLists.LEVELS, check.text, "of") == feeling:
				result.append([float(MadeLists.value(CharacterLists.LEVELS, check.text, "from")), title + " (only at this level)"])
	for talk: Resource in MadeLists.things_in(ValueList.TALKS).values():
		ask.call(talk.checks, "conversation \"%s\"" % talk.name)
		for block: TalkBlock in talk.blocks:
			for said in block.lines:
				ask.call(said.checks, "in \"%s\": %s" % [talk.name, said.text.left(40)])
			for answer in block.answers:
				ask.call(answer.checks, "in \"%s\": %s" % [talk.name, answer.text if answer.text else "another way"])
	for key in keys():
		for its: DayPlan in read(key).plans:
			ask.call(its.checks, "%s's day \"%s\"" % [read(key).name, its.name])
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return result


## "To "Close friend": 40 days of only talking, 5 days with the best gift every day."
func _how_long(feeling: String, level: String, talking: float) -> String:
	var goal: float = MadeLists.value(CharacterLists.LEVELS, level, "from")
	var best := 0.0
	for taste: String in MadeLists.records(CharacterLists.TASTES):
		if MadeLists.value(CharacterLists.TASTES, taste, "of") == feeling:
			best = maxf(best, taste_points(taste))
	var gifts := talking + best * float(Store.start_value("gifts_per_day"))
	return "To \"%s\": %s days of only talking, %s days with the best gift every day." % [MadeLists.title(CharacterLists.LEVELS, level),
		ceili(goal / talking) if talking > 0.0 else "endless", ceili(goal / gifts) if gifts > 0.0 else "endless"]


# --- What is wrong ------------------------------------------------------------


func problems_of(thing: Resource) -> PackedStringArray:
	return PackedStringArray(problems(thing).map(func(problem: Array) -> String: return problem[0]))


## [text, tab]
func problems(who: CharacterDef) -> Array[Array]:
	var result: Array[Array] = []
	for i in who.plans.size():
		var its: DayPlan = who.plans[i]
		if its.stops.is_empty():
			result.append(["The plan \"%s\" has no stops." % its.name, "Day"])
		if its.always_fits() and i < who.plans.size() - 1:
			result.append(["The plans after \"%s\" are never followed: it fits every day. Move it to the end." % its.name, "Day"])
		for n in its.stops.size():
			var stop := its.stops[n]
			if not _places.has(stop.place):
				result.append(["\"%s\", %s: %s" % [its.name, DayStop.time_text(stop.at), "there is no place \"%s\"." % stop.place if stop.place else "no place is chosen."], "Day"])
			if n > 0 and is_equal_approx(stop.at, its.stops[n - 1].at):
				result.append(["\"%s\" has two stops at %s." % [its.name, DayStop.time_text(stop.at)], "Day"])
		for check in its.checks:
			if check and ValueList.find(check.value, values).is_empty():
				result.append(["\"%s\": a condition has no value of the game." % its.name, "Day"])
	if who.plans:
		# Days of the week for which nothing sure is planned.
		var sure := {}
		for its: DayPlan in who.plans:
			if its.checks.is_empty() and its.seasons.is_empty() and its.dates.is_empty() and not its.birthday:
				for day: String in its.days if its.days else MadeLists.records(CalendarLists.WEEKDAYS).keys():
					sure[day] = true
		var missing := PackedStringArray()
		for day: String in MadeLists.records(CalendarLists.WEEKDAYS):
			if not sure.has(day):
				missing.append(MadeLists.title(CalendarLists.WEEKDAYS, day))
		if missing:
			result.append(["No plan is sure to fit on %s; %s may be nowhere then." % [", ".join(missing), who.name], "Day"])
		if who.body == null:
			result.append(["%s has no figure to walk around with." % who.name, "Edit"])
	for feeling: String in who.feelings:
		if ValueList.find(who.feelings[feeling], values).is_empty():
			result.append(["%s is counted in \"%s\", which is not a value of the game." % [MadeLists.title(CharacterLists.FEELINGS, feeling), who.feelings[feeling]], "Friendship"])
	return result
