@tool
extends "res://addons/ui_kit/editor_screen.gd"
## The "Characters" screen: who speaks. Name, color, one picture per mood, voice.
## Every character is one file in res://characters/; changes are saved right away.

var _list: VBoxContainer
var _form: VBoxContainer
var _new_name: LineEdit
var _voice: AudioStreamPlayer


func folder() -> String:
	return CharacterDef.FOLDER


func is_mine(file: Resource) -> bool:
	return file is CharacterDef


func make_new(title: String) -> Resource:
	var made := CharacterDef.new()
	made.name = title
	made.color = Color.from_hsv(fmod(keys().size() * 0.381 + 0.1, 1.0), 0.45, 0.92)
	return made


func _build(into: Control) -> void:
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", roundi(12 * unit))
	into.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 190 * unit
	split.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "New character"
	_new_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_name.text_submitted.connect(func(_text: String) -> void: _create_typed())
	row.add_child(_new_name)
	button(row, "Add", _create_typed)
	_list = _scroll(left)
	_form = _scroll(split)


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", roundi(6 * unit))
	scroll.add_child(box)
	return box


func _create_typed() -> void:
	var title := _new_name.text.strip_edges()
	if title:
		_new_name.text = ""
		create(title)


func refresh() -> void:
	if def and not ResourceLoader.exists(def.resource_path):
		def = null
	var all := keys()
	if def == null and not all.is_empty():
		def = read(all[0])
	_fill_list()
	_build_form()


func _on_changed(rebuild: bool) -> void:
	_fill_list()
	if rebuild:
		_build_form.call_deferred()


func _delete_note(_key: String) -> String:
	return "The lines it says in conversations stay, without a name and a picture."


func _fill_list() -> void:
	clear(_list)
	for key in keys():
		var character: CharacterDef = read(key)
		var item := button(_list, character.name, select.bind(key))
		item.icon = character.face(CharacterDef.NORMAL)
		item.add_theme_constant_override("icon_max_width", roundi(28 * unit))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = character == def
		_plain_icon(item)


## The editor paints the pictures of pressed buttons blue.
func _plain_icon(item: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		item.add_theme_color_override("icon_%s_color" % state, Color.WHITE)


func _build_form() -> void:
	clear(_form)
	if def == null:
		label(_form, "Add your first character on the left.")
		return
	head_row(_form)
	var top := HBoxContainer.new()
	_form.add_child(top)
	top.add_child(line(def, "name", "Name, as the player sees it"))
	var color := ColorPickerButton.new()
	color.color = def.color
	color.edit_alpha = false
	color.custom_minimum_size.x = 60 * unit
	color.tooltip_text = "Color of the name, and of its boxes in the Talks screen"
	color.pressed.connect(remember)
	color.color_changed.connect(func(to: Color) -> void:
		def.color = to
		changed())
	top.add_child(color)
	label(_form, "Faces", "title")
	label(_form, "One picture for each mood. Drag it in, or click to make one. A line of a conversation picks its mood; without a picture the normal one is shown.", "dim")
	var faces := HFlowContainer.new()
	faces.add_theme_constant_override("h_separation", roundi(10 * unit))
	_form.add_child(faces)
	for mood: String in def.faces:
		_face(faces, mood)
	button(_form, "+ Mood", func() -> void:
		remember()
		var number := 1
		var mood := "happy"
		while def.faces.has(mood):
			mood = (["happy", "sad", "angry", "surprised", "worried"] + ["mood %d" % number])[mini(number, 5)]
			number += 1
		def.faces[mood] = null
		changed(true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label(_form, "Voice", "title")
	label(_form, "A very short sound, heard again and again while the words appear.", "dim")
	var row := HBoxContainer.new()
	_form.add_child(row)
	var sound := EditorResourcePicker.new() if Engine.is_editor_hint() else null
	if sound:
		sound.base_type = "AudioStream"
		sound.edited_resource = def.voice
		sound.custom_minimum_size.x = 200 * unit
		sound.resource_changed.connect(func(to: Resource) -> void:
			remember()
			def.voice = to
			changed(true))
		row.add_child(sound)
	row.add_child(number(def, "voice_pitch", 0.3, 3.0, 0.05, "Pitch"))
	button(row, "▶ Listen", _listen).disabled = def.voice == null


func _face(parent: Control, mood: String) -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 104 * unit
	parent.add_child(column)
	var picture := Button.new()
	picture.custom_minimum_size = Vector2(104, 104) * unit
	picture.icon = def.faces[mood]
	picture.expand_icon = true
	picture.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picture.text = "" if picture.icon else "Drag a\npicture\nhere"
	picture.tooltip_text = "Drag a picture here from the FileSystem.\nClick: make one in the Icon Maker.\nRight click: remove."
	_plain_icon(picture)
	picture.pressed.connect(func() -> void:
		var stand_in := IconTarget.new()
		stand_in.name = "%s %s" % [def.name, mood]
		stand_in.icon = def.faces[mood]
		make_picture_for(stand_in, func() -> void: _set_face(mood, stand_in.icon)))
	picture.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_set_face(mood, null))
	picture.set_drag_forwarding(Callable(),
		func(_at: Vector2, data: Variant) -> bool: return dropped_picture(data) != null,
		func(_at: Vector2, data: Variant) -> void: _set_face(mood, dropped_picture(data)))
	column.add_child(picture)
	if mood == CharacterDef.NORMAL:
		var fixed := caption(mood)
		fixed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(fixed)
		return
	var row := HBoxContainer.new()
	column.add_child(row)
	var title := LineEdit.new()
	title.text = mood
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = "Name of the mood; press Enter to change it"
	var rename := func() -> void: rename_mood(mood, title.text.strip_edges())
	title.text_submitted.connect(func(_text: String) -> void: rename.call())
	title.focus_exited.connect(rename)
	row.add_child(title)
	button(row, "×", func() -> void:
		remember()
		def.faces.erase(mood)
		changed(true), "Remove this mood")


func _set_face(mood: String, picture: Texture2D) -> void:
	remember()
	def.faces[mood] = picture
	changed(true)


## The order of the moods stays.
func rename_mood(from: String, to: String) -> void:
	if def == null or to == "" or to == from or def.faces.has(to) or not def.faces.has(from):
		return
	remember()
	var faces: Dictionary[String, Texture2D] = {}
	for mood: String in def.faces:
		faces[to if mood == from else mood] = def.faces[mood]
	def.faces = faces
	changed(true)
	_rename_in_talks(from, to)


func _rename_in_talks(from: String, to: String) -> void:
	if not DirAccess.dir_exists_absolute(ValueList.TALKS):
		return
	for file in DirAccess.get_files_at(ValueList.TALKS):
		var talk := load(ValueList.TALKS + file) as TalkDef if file.ends_with(".tres") else null
		var found := false
		for block in talk.blocks if talk else []:
			for said: TalkLine in block.lines:
				if said.who == def.id() and said.mood == from:
					said.mood = to
					found = true
		if found:
			save(talk)


func _listen() -> void:
	_voice.stream = def.voice
	for i in 6:
		_voice.pitch_scale = def.voice_pitch * randf_range(0.94, 1.06)
		_voice.play()
		await get_tree().create_timer(0.07).timeout
