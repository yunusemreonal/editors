@tool
extends VBoxContainer
## "Make a series": from one item several others. Either stronger and stronger ones out of better materials, or the
## same one with every kind of damage. Every one can be changed on its card before anything is written.

signal closed

const Recipes = preload("weapon_recipes.gd")
const Drawer = preload("weapon_drawer.gd")
const Lists = preload("weapon_lists.gd")
const WAYS: Array[String] = ["Stronger and stronger", "One of each kind of damage"]
## The Items screen.
var screen: Control
var base: GearItem
var way := 0
var count := roundi(Lists.rule("series_count"))
## Every one is this much stronger than the one before.
var times := Lists.rule("series_times")
var is_rarer := true
var draws := true
## One for each new item: name, rarity, ratio (to the strength of the first), price, damage, look
var cards: Array[Dictionary] = []

var _title: Label
var _make: Button
var _options: HFlowContainer
var _list: VBoxContainer
var _is_busy := false


func build(owner_screen: Control) -> void:
	screen = owner_screen
	var top := HFlowContainer.new()
	add_child(top)
	screen.button(top, "◀ Back", func() -> void: closed.emit())
	_title = screen.caption("")
	_title.add_theme_color_override("font_color", screen.TITLE_COLOR)
	top.add_child(_title)
	_make = screen.button(top, "", make_all)
	_options = screen.flow(self)
	_list = screen.scroll_box(self)


func open(item: GearItem) -> void:
	base = item
	way = 0
	draws = Recipes.is_weapon(item)
	_title.text = "A series from %s" % item.name
	plan()


func is_weapon() -> bool:
	return Recipes.is_weapon(base)


# --- Planning -----------------------------------------------------------------


## Fills the cards again.
func plan() -> void:
	cards.clear()
	var rarities: Array = screen.rarities()
	var first := maxi(rarities.find(base.rarity), 0)
	var look := Drawer.read(base.icon.resource_path) if base.icon else {}
	if is_weapon() and look.is_empty():
		look = Recipes.look_for(Recipes.guess_kind(base), base.damage_kind, base.rarity, _color(base.damage_kind))
		look["material"] = _material_in(base.name) if _material_in(base.name) else str(look.get("material", ""))
	if way == 0:
		var from: String = look.get("material", _material_in(base.name))
		var steps: Array[String] = []
		if from:
			steps = _ladder_from(from)
		for i in count:
			var rarity: String = rarities[mini(first + floori(float(i + 1) * (rarities.size() - first) / (count + 1.0) + 0.001), rarities.size() - 1)] if is_rarer else base.rarity
			var material: String = steps[i] if i < steps.size() else ""
			var card := {"rarity": rarity, "ratio": pow(times, i + 1), "damage": base.damage_kind, "look": look.duplicate()}
			if material:
				card["name"] = "%s %s" % [word_of(material), _bare(base.name, false)]
				card["look"].merge(Drawer.made_of(material), true)
			else:
				card["name"] = "%s %s" % [base.name, ["II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][mini(i, 8)]]
			cards.append(card)
	else:
		for kind: String in screen.damage_kinds():
			if kind == base.damage_kind or kind == BattleLists.PLAIN:
				continue
			var words := Recipes.damage_words(kind)
			var card := {"name": "%s %s" % [words[0], _bare(base.name, true)], "rarity": base.rarity, "ratio": 1.0, "damage": kind, "look": look.duplicate()}
			card["look"].merge({"light": Recipes.light_of(kind), "glow": "#" + _color(kind).to_html(false)}, true)
			cards.append(card)
	var used: Array = screen._items.values().map(func(item: GearItem) -> String: return item.name)
	for card in cards:
		if used.has(card["name"]):
			card["name"] += " II"
		card["price"] = price_of(card)
	_show_all.call_deferred()


func _color(kind: String) -> Color:
	return screen.damage_kinds().get(kind, Color("#ff8a3c"))


## Materials from the poorest to the finest.
static func ladder() -> Array:
	return MadeLists.keys_with(Lists.MATERIALS, "ladder")


## "Rusty" is not only what the list calls it: the first name of a material is what new weapons are called after.
static func word_of(material: String) -> String:
	return MadeLists.title(Lists.MATERIALS, material)


## Everything a material is called.
static func words_of(material: String) -> Array:
	return [MadeLists.title(Lists.MATERIALS, material)] + MadeLists.value(Lists.MATERIALS, material, "called")


static func _material_in(text: String) -> String:
	for one: String in ladder():
		for word: String in words_of(one):
			if text.to_lower().contains(word.to_lower()):
				return one
	return ""


## The better materials; if there are too few of them, from the first one on.
func _ladder_from(material: String) -> Array[String]:
	var all: Array[String] = []
	all.assign(ladder())
	var at := all.find(material)
	return all.slice(at + 1) if all.size() - at - 1 >= count else all.slice(maxi(all.size() - count, 0))


## "Rusty Sword" -> "Sword". all_words: also what says which damage it does.
static func _bare(text: String, all_words: bool) -> String:
	var known := []
	for one: String in ladder():
		known.append_array(words_of(one))
	if all_words:
		for kind: String in MadeLists.records(BattleLists.DAMAGE):
			known.append_array(Recipes.damage_words(kind))
	var left := PackedStringArray()
	for word in text.split(" ", false):
		if not known.has(word):
			left.append(word)
	return " ".join(left) if left else text


## Of the weapons that are this strong and this rare; for other things from the price of the first one.
func price_of(card: Dictionary) -> int:
	if not is_weapon():
		return Recipes.round_price(maxf(base.price, 5) * pow(card["ratio"], Lists.rule("others_price")))
	if way == 1:
		return base.price
	var others: Array = screen._items.values().filter(func(item: GearItem) -> bool: return Recipes.is_weapon(item))
	var usual := func(target: float, rarity: String) -> float: return Recipes.usual_price(target, Recipes.is_far(base), rarity, screen.rarities(), others, screen.plain_numbers)
	return Recipes.round_price(maxf(base.price, 1) * usual.call(strength() * card["ratio"], card["rarity"]) / usual.call(strength(), base.rarity))


func strength() -> float:
	return Recipes.strength(base, screen.plain_numbers)


# --- Screen -------------------------------------------------------------------


func _show_all() -> void:
	screen.clear(_options)
	_options.add_child(screen.options(WAYS if is_weapon() else WAYS.slice(0, 1), way, func(at: int) -> void:
		way = at
		plan()))
	if way == 0:
		_options.add_child(screen.number_box(count, 1, 9, 1, func(to: float) -> void:
			count = int(to)
			plan()))
		_options.add_child(screen.caption("of them, each × "))
		_options.add_child(screen.number_box(times, 1.0, 5.0, 0.05, func(to: float) -> void:
			times = to
			plan()))
		_options.add_child(screen.caption("as strong as the one before"))
		_tick("Rarer and rarer", is_rarer, func(on: bool) -> void:
			is_rarer = on
			plan())
	if is_weapon():
		_tick("Draw a picture for each", draws, func(on: bool) -> void:
			draws = on
			_show_all.call_deferred())
	screen.clear(_list)
	_card(-1)
	for at in cards.size():
		_card(at)
	_make.text = "Make %d item%s" % [cards.size(), "" if cards.size() == 1 else "s"]
	_make.disabled = cards.is_empty()


func _tick(text: String, on: bool, picked: Callable) -> void:
	var made := CheckBox.new()
	made.text = text
	made.button_pressed = on
	made.toggled.connect(picked)
	_options.add_child(made)


## -1: the one they are made from.
func _card(at: int) -> void:
	var unit: float = screen.unit
	var row := HBoxContainer.new()
	screen.card(_list).add_child(row)
	var picture: Texture2D = base.icon
	if at >= 0 and draws:
		picture = Drawer.texture(Drawer.icon(cards[at]["look"]), unit)
	var face := Button.new()
	face.icon = picture
	face.expand_icon = true
	face.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face.custom_minimum_size = Vector2(54, 54) * unit
	screen.plain_icon(face)
	row.add_child(face)
	if at < 0:
		face.disabled = true
		face.add_theme_color_override("icon_disabled_color", Color.WHITE)
		var words := "%s, %s, %d coins" % [base.name, MadeLists.title(ItemLists.RARITIES, base.rarity), base.price]
		if is_weapon():
			words += ", %s damage per second" % ValueList.short(snappedf(strength(), 0.1))
		var made_from: Label = screen.label(row, words + ". The new ones are made from it.", "dim")
		made_from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made_from.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	var card := cards[at]
	face.disabled = not draws
	face.add_theme_color_override("icon_disabled_color", Color.WHITE)
	face.tooltip_text = "Click: other parts, the same material" if draws else ""
	face.pressed.connect(func() -> void:
		var old: Dictionary = card["look"]
		var keep := {"light": old["light"], "glow": old["glow"], "material": old["material"], "metal": old["metal"], "trim": old["trim"], "family": old["family"]}
		var kind := Recipes.guess_kind(base)
		if Recipes.of(kind, "family") != old["family"]:
			keep["head"] = old["head"]
		card["look"] = Recipes.look_for(kind, card["damage"], card["rarity"], _color(card["damage"]), keep)
		_show_all.call_deferred())
	var flow: HFlowContainer = screen.flow(row)
	var title := LineEdit.new()
	title.text = card["name"]
	title.custom_minimum_size.x = 170 * unit
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(text: String) -> void: card["name"] = text)
	flow.add_child(title)
	flow.add_child(screen.options(screen.rarity_names(), screen.rarities().find(card["rarity"]), func(to: int) -> void: card["rarity"] = screen.rarities()[to]))
	if is_weapon():
		flow.add_child(screen.number_box(snappedf(strength() * card["ratio"], 0.1), 0.5, 1000, 0.1, func(to: float) -> void: card["ratio"] = to / strength()))
		flow.add_child(screen.caption("damage/s"))
	else:
		flow.add_child(screen.caption("×"))
		flow.add_child(screen.number_box(card["ratio"], 0.1, 100, 0.05, func(to: float) -> void:
			card["ratio"] = to
			_show_all.call_deferred()))
		flow.add_child(screen.caption("as strong"))
	flow.add_child(screen.number_box(card["price"], 0, 100000, 1, func(to: float) -> void: card["price"] = int(to)))
	flow.add_child(screen.caption("coins"))
	if not is_weapon():
		var words := PackedStringArray()
		var known := ValueList.list()
		var made := made_from(card)
		for change: ValueChange in made.changes:
			if change:
				words.append(ValueList.change_text(change, known))
		for power: FightPower in made.powers:
			if power:
				words.append(power.words())
		screen.label(flow, ", ".join(words), "dim").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var away: Button = screen.button(row, "×", func() -> void:
		cards.remove_at(at)
		_show_all.call_deferred(), "Not this one")
	away.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


# --- Making them --------------------------------------------------------------


## The item of a card, without its own picture.
func made_from(card: Dictionary) -> GearItem:
	var made := base.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as GearItem
	made.name = card["name"].strip_edges()
	made.rarity = card["rarity"]
	made.price = card["price"]
	# A set would get more pieces than somebody can wear.
	made.set_key = ""
	for level: ItemLevel in made.levels:
		if level and base.price > 0:
			level.price = Recipes.round_price(level.price * float(card["price"]) / base.price)
	if card["damage"] != base.damage_kind:
		_give_damage(made, card["damage"])
	var ratio: float = card["ratio"]
	if is_weapon():
		Recipes.tune(made, strength() * ratio, screen.plain_numbers)
	else:
		for change: ValueChange in made.changes:
			if change and not is_drawback(change):
				change.amount = scaled(change, ratio)
	for power: FightPower in made.powers:
		if power and power.amount > 0:
			power.amount = maxi(roundi(power.amount * ratio), 1)
	if made.recipe:
		made.recipe.merge({"name": made.name, "rarity": made.rarity, "damage": made.damage_kind, "strength": snappedf(strength() * ratio, 0.1), "price": made.price}, true)
	return made


## Heavy armor makes slow; a better one does not have to make slower. For waiting times less is better.
static func is_drawback(change: ValueChange) -> bool:
	var is_wait := ItemLists.is_less_better(change.value)
	match change.how():
		"multiply":
			return change.amount > 1.0 if is_wait else change.amount < 1.0
		"divide":
			return change.amount < 1.0 if is_wait else change.amount > 1.0
		"add":
			return change.amount > 0.0 if is_wait else change.amount < 0.0
		"take":
			return change.amount < 0.0 if is_wait else change.amount > 0.0
	return false


## +4 becomes +5, × 1.1 becomes × 1.125; "set to" stays.
static func scaled(change: ValueChange, ratio: float) -> float:
	match change.how():
		"add", "take":
			var to := change.amount * ratio
			if change.amount == roundf(change.amount):
				# A whole number grows by at least one.
				return change.amount if ratio == 1.0 else signf(change.amount) * maxf(roundf(absf(to)), absf(change.amount) + (1.0 if ratio > 1.0 else 0.0))
			return snappedf(to, 0.01)
		"multiply", "divide":
			return snappedf(maxf(1.0 + (change.amount - 1.0) * ratio, 0.05), 0.01)
	return change.amount


func _give_damage(made: GearItem, kind: String) -> void:
	var fitting := Recipes.effects_of(kind)
	var old := Recipes.effects_of(made.damage_kind)
	var effect: String = fitting[0] if fitting else ""
	var picture := MadeLists.picture(BattleLists.DAMAGE, kind, "shot")
	var has_effect := false
	for move: WeaponMove in made.moves + [made.charged]:
		if move == null:
			continue
		if move.effect and old.has(move.effect):
			move.effect = effect
			has_effect = true
		if move.damage_kind == made.damage_kind:
			move.damage_kind = ""
		if picture and move.kind == WeaponMove.Kind.SHOT and move.turns > 0.0:
			move.shot_picture = picture
	if effect and not has_effect:
		for move: WeaponMove in made.moves:
			if move and move.effect == "":
				move.effect = effect
				move.effect_chance = 0.25
	for power: FightPower in made.powers:
		if power and made.damage_kind and power.kind == made.damage_kind:
			power.kind = kind
		if power and power.effect and old.has(power.effect):
			power.effect = effect
	made.damage_kind = kind


## Returns the keys of the new items.
func make_all() -> PackedStringArray:
	var result := PackedStringArray()
	if _is_busy or cards.is_empty():
		return result
	_is_busy = true
	var items: Array[GearItem] = []
	var files: Array[PackedStringArray] = []
	var all_files := PackedStringArray()
	for card in cards:
		var made := made_from(card)
		if made.name == "":
			made.name = base.name + " copy"
		items.append(made)
		files.append(Drawer.save(card["look"], screen.plain(made.name)) if is_weapon() and draws else PackedStringArray())
		all_files.append_array(files.back())
	# All pictures at once; one by one takes long.
	await screen.import_files(all_files)
	for i in items.size():
		if files[i].size() == 2:
			items[i].icon = load(files[i][0])
			items[i].held = load(files[i][1])
		result.append(screen.write_new(items[i], items[i].name))
	screen.scan()
	screen.select(result[0])
	_is_busy = false
	closed.emit()
	return result
