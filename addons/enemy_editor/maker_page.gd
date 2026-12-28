@tool
extends "res://addons/battle_rows/battle_screen.gd"
## The page "Enemy Maker". A new one: choose a role, a family and how hard it should be, and get a whole enemy with
## attacks, powers and a picture. Versions: a fire one, a big one, a king... of an enemy that is there, several at once.

const Recipes = preload("res://addons/battle_rows/enemy_recipes.gd")
const Fitter = preload("res://addons/battle_rows/enemy_fitter.gd")
const Figures = preload("res://addons/battle_rows/figure_parts.gd")
const FigurePage = preload("figure_page.gd")
const SizeView = preload("size_view.gd")
const Trial = preload("res://mechanics/enemies/trial_fight.gd")

const TOO_EASY := "This player steps aside almost every time. Numbers alone do not change that: give it a second attack, a larger one, or one that is harder to dodge."

## func(key of an enemy)
var open := Callable()
## func(figure): draws it on the page Figures
var open_figure := Callable()
## Key of the enemy versions are made of; "" for a new one.
var base := ""

var role := ""
var figure := {}
var made: EnemyDef
var _damage := ""
var _family := ""
var _strength := 1.0
var _title := ""
var _is_fitted := false
## Key of a version -> chosen?
var _chosen := {}
var _fitter := Fitter.new()
var _is_working := false
var _usual := {}
## How a fight with one of the enemies goes that are there, on average: {time, lost}
var _usual_result := {}
## These still have to be fought to know that.
var _others: Array[EnemyDef] = []
var _fought: Array[Dictionary] = []

var _roles: VBoxContainer
var _form_box: VBoxContainer
var _result: VBoxContainer
var _view: SizeView
var _numbers: Label
var _progress: ProgressBar
var _choice: OptionButton
var _message: Label


func _build(into: Control) -> void:
	var all := VBoxContainer.new()
	into.add_child(all)
	var top := HBoxContainer.new()
	all.add_child(top)
	top.add_child(caption("Make"))
	_choice = OptionButton.new()
	_choice.clip_text = true
	_choice.fit_to_longest_item = false
	_choice.custom_minimum_size.x = 260 * unit
	_choice.add_theme_constant_override("icon_max_width", roundi(18 * unit))
	_choice.get_popup().add_theme_constant_override("icon_max_width", roundi(18 * unit))
	_choice.item_selected.connect(func(at: int) -> void:
		base = _choice.get_item_metadata(at)
		refresh.call_deferred())
	top.add_child(_choice)
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(split)
	_roles = scroll_box(split)
	_roles.get_parent().custom_minimum_size.x = 190 * unit
	_roles.get_parent().size_flags_stretch_ratio = 0.6
	var right := HSplitContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_form_box = scroll_box(right)
	_form_box.get_parent().custom_minimum_size.x = 230 * unit
	_result = scroll_box(right)
	_result.get_parent().custom_minimum_size.x = 210 * unit
	_message = label(all, "", "dim")


func refresh() -> void:
	if not is_visible_in_tree():
		return
	read_plain()
	_usual = Recipes.usual(EnemyDef.all())
	_usual_result = {}
	_choice.clear()
	_choice.add_item("a new enemy")
	_choice.set_item_metadata(0, "")
	var all := EnemyDef.all()
	for key: String in all:
		_choice.add_item("versions of: " + all[key].name)
		_choice.set_item_icon(-1, all[key].picture)
		_choice.set_item_metadata(-1, key)
		if key == base:
			_choice.select(_choice.item_count - 1)
	if not all.has(base):
		base = ""
	if base:
		_show_versions()
	else:
		if not MadeLists.has(EnemyLists.ROLES, role):
			role = MadeLists.records(EnemyLists.ROLES).keys()[0] if MadeLists.records(EnemyLists.ROLES) else ""
		if figure.is_empty():
			figure = Figures.from_list(Figures.for_role(role).pick_random()) if role and Figures.for_role(role) else Figures.surprise()
		_show_new()


# --- A new one ----------------------------------------------------------------


func _show_new() -> void:
	clear(_roles)
	label(_roles, "What is it for?", "title")
	for key: String in MadeLists.records(EnemyLists.ROLES):
		var item := button(_roles, MadeLists.title(EnemyLists.ROLES, key), pick_role.bind(key), MadeLists.value(EnemyLists.ROLES, key, "about"))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.toggle_mode = true
		item.button_pressed = key == role
	button(_roles, "Change the roles...", open_definitions.bind(EnemyLists.ROLES["file"], role)).flat = true
	clear(_form_box)
	if role == "":
		label(_form_box, "There is no role. Make one: \"Change the roles...\"", "dim")
		clear(_result)
		return
	label(_form_box, MadeLists.title(EnemyLists.ROLES, role), "title")
	label(_form_box, MadeLists.value(EnemyLists.ROLES, role, "about"), "dim")
	var name_edit := LineEdit.new()
	name_edit.text = _title
	name_edit.placeholder_text = suggested_name()
	name_edit.text_changed.connect(func(text: String) -> void: _title = text)
	choice_row(_form_box, "Name", name_edit)
	choice_row(_form_box, "Family", record_picker(EnemyLists.FAMILIES, _family, func(key: String) -> void:
		_family = key
		make_again(), "(none)"))
	choice_row(_form_box, "Its damage", record_picker(BattleLists.DAMAGE, _damage, func(key: String) -> void:
		_damage = "" if key == BattleLists.PLAIN else key
		make_again()))
	var strong := number_box(_strength * 100.0, 10, 1000, 5, func(to: float) -> void:
		_strength = to / 100.0
		make_again())
	strong.suffix = "%"
	choice_row(_form_box, "Strength", strong, "Of its health and damage. 100%: fits the enemies you have")
	label(_form_box, "Picture", "title")
	var tools := flow(_form_box)
	button(tools, "Another one", func() -> void:
		var able := Figures.for_role(role)
		var now := figure
		for again in 6:
			figure = Figures.from_list(able.pick_random()) if able.size() > 1 and again < 5 else Figures.surprise()
			if figure != now:
				break
		_show_result.call_deferred(), "One of the ready-made figures for this role")
	button(tools, "Other colors", func() -> void:
		figure["colors"] = Figures.surprise()["colors"]
		_show_result.call_deferred())
	button(tools, "Any figure", func() -> void:
		figure = Figures.surprise()
		_show_result.call_deferred())
	button(tools, "Draw it myself...", func() -> void: open_figure.call(figure))
	label(_form_box, "How hard is it?", "title")
	label(_form_box, "The %s player fights the enemies you have, then this one. Its health, damage and times are changed until it is as hard as its role says, compared to them." % MadeLists.title(EnemyLists.PLAYERS, Trial.judge()).to_lower(), "dim")
	var fit_row := flow(_form_box)
	button(fit_row, "Try and adjust", fit, "Takes a few seconds")
	button(fit_row, "Start over", make_again, "Its numbers as the role gives them")
	_progress = ProgressBar.new()
	_progress.max_value = 1.0
	_progress.visible = _is_working
	_form_box.add_child(_progress)
	if made == null:
		make_again()
	else:
		_show_result()


func suggested_name() -> String:
	return MadeLists.title(EnemyLists.ROLES, role)


func pick_role(key: String) -> void:
	role = key
	figure = Figures.from_list(Figures.for_role(role).pick_random()) if Figures.for_role(role) else Figures.surprise()
	make_again()
	_show_new.call_deferred()


func set_figure(to: Dictionary) -> void:
	figure = to
	base = ""


## The enemy as the role gives it, with what was chosen here.
func make_again() -> void:
	_is_working = false
	_is_fitted = false
	var like := _usual.duplicate()
	like["health"] *= _strength
	like["damage"] *= _strength
	made = Recipes.make(role, suggested_name(), like, Recipes.smallest(EnemyDef.all()), _damage)
	made.family = _family
	_show_result.call_deferred()


func _show_result() -> void:
	if made == null or base:
		return
	clear(_result)
	made.picture = Figures.texture(figure, "calm", 1.0, Figures.box_of(figure))
	_view = SizeView.new()
	_view.unit = unit
	_view.custom_minimum_size = Vector2(190, 190) * unit
	_view.size_changed.connect(func(key: String, to: float) -> void:
		made.set(key, to)
		_view.queue_redraw())
	_result.add_child(_view)
	_view.show_def(made)
	_numbers = label(_result, _words_about(made))
	button(_result, "✓ Make this enemy", create_new, "Writes res://enemies/... and its pictures").add_theme_color_override("font_color", TITLE_COLOR)
	if _is_fitted and _fitter.result:
		label(_result, "In a fight: %.0f s, the player loses %.1f health. Wanted: %.0f s and %.1f." % [_fitter.result["time"], _fitter.result["lost"], _fitter.wanted["time"], _fitter.wanted["lost"]], "dim")
		if _fitter.is_too_easy():
			label(_result, TOO_EASY, "warning")


func _words_about(foe: EnemyDef) -> String:
	var lines := PackedStringArray(["Health %d, speed %d" % [foe.most_health(), roundi(foe.speed)]])
	for attack: EnemyAttack in foe.attacks:
		var with := EffectDef.read(attack.effect)
		lines.append("%s: %s%s%s" % [attack.name, "%d %s" % [attack.damage, "damage" if attack.hurts() else "health"] if attack.damage else MadeLists.title(EnemyLists.ATTACKS, attack.kind).to_lower(), " (%s)" % BattleLists.damage_name(attack.damage_kind) if attack.damage_kind else "", ", " + with.name if with else ""])
	for power: FightPower in foe.powers:
		lines.append(power.words())
	for phase: EnemyPhase in foe.phases:
		lines.append("Below %d%% health: %s" % [roundi(phase.below * 100.0), phase.name])
	return "\n".join(lines)


## The versions in their own colors. For the preview only in memory; new files when they are made.
func repaint(foe: EnemyDef, key: String, name: String) -> void:
	var to: Color = MadeLists.value(EnemyLists.VARIANTS, key, "tint")
	if to == Color.WHITE:
		return
	var from := EnemyDef.read(base)
	var text := Figures.recolored(foe.picture, to)
	if text == "":
		return
	foe.tint = from.tint
	if name == "":
		foe.picture = ImageTexture.create_from_image(Figures.image(text))
		return
	# Many attacks share a picture: old picture -> new file
	var files := {}
	var pictures: Array[Texture2D] = [foe.picture]
	for attack: EnemyAttack in foe.attacks:
		if attack:
			pictures.append_array([attack.ready_picture, attack.hit_picture])
	DirAccess.make_dir_recursive_absolute(FigurePage.PICTURES)
	for picture in pictures:
		if picture == null or files.has(picture):
			continue
		var drawn := Figures.recolored(picture, to)
		if drawn == "":
			continue
		var path := "%s%s_%d.svg" % [FigurePage.PICTURES, name, files.size() + 1]
		var number := 1
		while FileAccess.file_exists(path):
			number += 1
			path = "%s%s_%d_%d.svg" % [FigurePage.PICTURES, name, files.size() + 1, number]
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(drawn)
		file.close()
		files[picture] = path
	await Icons.take_in(PackedStringArray(files.values()), get_tree())
	var now := func(picture: Texture2D) -> Texture2D: return load(files[picture]) if files.has(picture) else picture
	foe.picture = now.call(foe.picture)
	for attack: EnemyAttack in foe.attacks:
		if attack:
			attack.ready_picture = now.call(attack.ready_picture)
			attack.hit_picture = now.call(attack.hit_picture)


## Lets the player fight the usual enemy first, then this one, and changes this one until it fits its role.
func fit() -> void:
	if _is_working or made == null:
		return
	_is_working = true
	_progress.visible = true
	_progress.value = 0.0
	if _usual_result:
		_fit_made()
		return
	_fought.clear()
	_others.clear()
	for foe: EnemyDef in EnemyDef.all().values():
		if MadeLists.value(EnemyLists.RANKS, foe.rank, "bar") != "screen" and _others.size() < 12:
			_others.append(foe)
	if _others.size() < 3:
		_others = [Recipes.make("fighter" if MadeLists.has(EnemyLists.ROLES, "fighter") else role, "Usual", _usual)]
	_fight_other()


func _fight_other() -> void:
	_fitter.measure(_others.pop_back(), GearRules.numbers(plain_numbers, []), Trial.judge(), 12)


func _fit_made() -> void:
	var hard: float = MadeLists.value(EnemyLists.ROLES, role, "hard") * _strength
	var tough: float = MadeLists.value(EnemyLists.ROLES, role, "tough") * _strength
	_fitter.fit(made, GearRules.numbers(plain_numbers, []), Trial.judge(), maxf(_usual_result["lost"], 0.3) * hard, maxf(_usual_result["time"], 2.0) * tough)


func _process(_delta: float) -> void:
	if not _is_working or not is_visible_in_tree():
		return
	var is_done := _fitter.work(14)
	if is_instance_valid(_progress):
		# A third for the others, the rest for this one.
		var fought := _fought.size() / maxf(_fought.size() + _others.size() + 1.0, 1.0)
		_progress.value = 0.3 + _fitter.progress() * 0.7 if _fitter.is_fitting else fought * 0.3
	if not is_done:
		return
	if not _fitter.is_fitting:
		_fought.append(_fitter.result.duplicate())
		if _others:
			_fight_other()
			return
		_usual_result = {"time": 0.0, "lost": 0.0}
		for one in _fought:
			for key: String in _usual_result:
				_usual_result[key] += one[key] / _fought.size()
		_fit_made()
		return
	_is_working = false
	_is_fitted = true
	made = _fitter.foe
	_progress.visible = false
	_show_result()


func create_new() -> void:
	var title := _title.strip_edges() if _title.strip_edges() else suggested_name()
	made.name = title
	made.picture = null
	_message.text = "Drawing..."
	# The tallest pose decides how large the picture is; the enemy itself should be as tall as its role says.
	made.tall = roundf(made.tall / Figures.filled(figure))
	var pictures: Dictionary = await FigurePage.write_pictures(figure, plain(title) if plain(title) else "enemy", get_tree())
	FigurePage.put_pictures(made, pictures)
	var key := write_new(made, title)
	scan()
	_message.text = "%s is in the list now." % title
	made = null
	_title = ""
	open.call(key)


func folder() -> String:
	return EnemyDef.FOLDER


# --- Versions -----------------------------------------------------------------


func _show_versions() -> void:
	var from := EnemyDef.read(base)
	clear(_roles)
	label(_roles, "Which ones?", "title")
	for key: String in MadeLists.records(EnemyLists.VARIANTS):
		var pick := CheckBox.new()
		pick.text = MadeLists.title(EnemyLists.VARIANTS, key)
		pick.button_pressed = _chosen.get(key, false)
		pick.toggled.connect(func(on: bool) -> void:
			_chosen[key] = on
			_show_chosen.call_deferred())
		_roles.add_child(pick)
	button(_roles, "Change these...", open_definitions.bind(EnemyLists.VARIANTS["file"])).flat = true
	clear(_result)
	var view := SizeView.new()
	view.unit = unit
	view.custom_minimum_size = Vector2(190, 190) * unit
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label(_result, from.name, "title")
	_result.add_child(view)
	view.show_def(from)
	label(_result, _words_about(from))
	_show_chosen()


## key of the version -> the enemy
func versions() -> Dictionary[String, EnemyDef]:
	var result: Dictionary[String, EnemyDef] = {}
	var from := EnemyDef.read(base)
	for key: String in MadeLists.records(EnemyLists.VARIANTS):
		if from and _chosen.get(key, false):
			result[key] = Recipes.variant(from, key, Recipes.smallest(EnemyDef.all(), base))
	return result


func _show_chosen() -> void:
	if base == "":
		return
	clear(_form_box)
	var all := versions()
	if all.is_empty():
		label(_form_box, "Tick some on the left. Each becomes an enemy of its own, with a file you can change afterwards.", "dim")
		return
	button(_form_box, "✓ Make %s" % ("this one" if all.size() == 1 else "these %d" % all.size()), create_versions).add_theme_color_override("font_color", TITLE_COLOR)
	for key in all:
		var foe := all[key]
		repaint(foe, key, "")
		var box := card(_form_box)
		var row := HBoxContainer.new()
		box.add_child(row)
		var face := TextureRect.new()
		face.texture = foe.picture
		face.modulate = foe.tint
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(56, 56) * unit
		row.add_child(face)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		label(words, foe.name, "title")
		label(words, _words_about(foe), "dim")


## No two enemies with the same name.
func _free_title(title: String) -> String:
	var names := EnemyDef.all().values().map(func(foe: EnemyDef) -> String: return foe.name)
	var result := title
	var number := 2
	while result in names:
		result = "%s %d" % [title, number]
		number += 1
	return result


func create_versions() -> void:
	var first := ""
	var all := versions()
	_message.text = "Drawing..."
	for version in all:
		var foe := all[version]
		foe.name = _free_title(foe.name)
		await repaint(foe, version, plain(foe.name))
		var key := write_new(foe, foe.name)
		first = first if first else key
	_message.text = "%d new enemies." % all.size()
	scan()
	_chosen.clear()
	if first:
		open.call(first)
