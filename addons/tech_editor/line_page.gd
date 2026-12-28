@tool
extends ScrollContainer
## "New line": several technologies in a row that change the same value, each longer, dearer and maybe stronger than the last.
## Better tools 1, 2, 3...

const Values = preload("res://mechanics/events/event_values.gd")
const NUMBERS := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

## The Tech screen.
var screen: Node
var line_name := ""
var count := 3
var days := 15
var cost := 100
var growth := 1.6
var branch := ""
var value := ""
var action := 1
var amount := 1.1
var amount_growth := 1.0
## Key of the technology it begins after; "" for none.
var after := ""
var picture_from := ""
var _box: VBoxContainer
var _preview: Label


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	vertical_scroll_mode = SCROLL_MODE_RESERVE
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_box)


func begin() -> void:
	after = screen.def.id() if screen.def else ""
	branch = screen.def.branch if screen.def else ""
	picture_from = after
	if value == "" and Values.list(true):
		value = Values.list(true)[0]["key"]
		for thing in Values.list(true):
			if thing["key"] == "work_speed":
				value = "work_speed"
	screen.clear(_box)
	screen.label(_box, "Several technologies one after the other", "title")
	var title := LineEdit.new()
	title.text = line_name
	title.placeholder_text = "Better tools"
	title.text_changed.connect(func(text: String) -> void:
		line_name = text
		_show_preview())
	screen.titled(_box, "Name", title)
	_number("How many", "count", 1, 10, 1)
	_number("The first takes", "days", 1, 1000, 1, "days")
	_number("The first costs", "cost", 0, 100000, 5, Values.title_of("money"))
	_number("Every next one", "growth", 0.1, 10, 0.05, "× as long and dear")
	screen.titled(_box, "Branch", screen.record_picker(ResearchLists.BRANCHES, branch, func(key: String) -> void: branch = key, "(no branch)"))
	var techs: Array[Dictionary] = [{"key": "", "title": "Nothing: from the start", "group": ""}]
	techs.append_array(screen.tech_things())
	screen.titled(_box, "Comes after", screen.picker(techs, after, func(key: String) -> void: after = key))
	screen.label(_box, "What each of them changes", "title")
	screen.titled(_box, "Value", screen.picker(Values.list(true), value, func(key: String) -> void:
		value = key
		_show_preview()))
	screen.titled(_box, "How", screen.options(screen.ACTIONS, action, func(to: int) -> void:
		action = to
		_show_preview()))
	_number("By", "amount", -100000, 100000, 0.01)
	_number("Every next one", "amount_growth", 0.1, 10, 0.05, "× as strong")
	_preview = screen.label(_box, "", "dim")
	var row := HBoxContainer.new()
	_box.add_child(row)
	screen.button(row, "Make them", make)
	_show_preview()


func _number(title: String, key: String, low: float, high: float, step: float, ending := "") -> void:
	var box: SpinBox = screen.number_box(get(key), low, high, step, func(to: float) -> void:
		set(key, to)
		_show_preview())
	box.suffix = ending
	screen.titled(_box, title, box)


## The amount of one step. When multiplying only the part above or below 1 grows: ×1.1, ×1.2, ×1.4
func amount_of(step: int) -> float:
	var by := pow(amount_growth, step)
	return snappedf(1.0 + (amount - 1.0) * by if action == 1 else amount * by, 0.001)


func _title_of(step: int) -> String:
	var title := line_name.strip_edges() if line_name.strip_edges() else "Better tools"
	return title if count == 1 else "%s %s" % [title, NUMBERS[step + 1]]


func _effect(step: int) -> EventEffect:
	var effect := EventEffect.new()
	effect.value = value
	effect.action = action
	effect.amount = amount_of(step)
	return effect


func _show_preview() -> void:
	var lines := PackedStringArray()
	for step in count:
		lines.append("%s: %d days, %d · %s" % [_title_of(step), roundi(days * pow(growth, step)), roundi(cost * pow(growth, step)), Values.effect_text(_effect(step))])
	_preview.text = "\n".join(lines)


func make() -> Array[String]:
	var made_keys: Array[String] = []
	var before := after
	var start: Resource = screen.read(after) if after else null
	var picture: Texture2D = start.icon if start else null
	for step in count:
		var made: TechDef = screen.make_new(_title_of(step))
		made = screen.fresh(made)
		made.icon = picture
		made.days = maxi(roundi(days * pow(growth, step)), 1)
		made.cost = roundi(cost * pow(growth, step))
		made.branch = branch
		made.needs.clear()
		if before:
			made.needs.append(before)
			made.cell = screen.free_cell(screen.read(before).cell + Vector2i(1, 0))
		made.effects.assign([_effect(step)])
		before = screen.write_new(made, made.name)
		made_keys.append(before)
		screen.reload()
	screen.scan()
	screen.select(made_keys[0])
	screen.show_tree()
	return made_keys
