@tool
extends VBoxContainer
## Trying something in a fight: who plays, how many enemies, again, slow. Used by the Items and the Enemies screens.

signal restart_wanted
signal game_wanted

const Arena = preload("arena.gd")

var arena: Arena
var skill: OptionButton
var how_many: SpinBox
## "Enemies: 2", kept together.
var against: HBoxContainer
## The row above the fight; the screens put more into it.
var row: HFlowContainer
var last: Label


## screen: the one that makes the rows.
func build(screen: Control, unit: float) -> void:
	row = HFlowContainer.new()
	add_child(row)
	row.add_child(screen.caption("Player:"))
	skill = screen.options(Arena.Trial.SKILL_NAMES, 0, func(_at: int) -> void: restart_wanted.emit())
	row.add_child(skill)
	against = HBoxContainer.new()
	row.add_child(against)
	against.add_child(screen.caption("Enemies:"))
	how_many = screen.number_box(1, 1, 8, 1, func(_to: float) -> void: restart_wanted.emit())
	how_many.allow_greater = false
	against.add_child(how_many)
	screen.button(row, "Again", func() -> void: restart_wanted.emit())
	var slow := CheckBox.new()
	slow.text = "Slow"
	slow.tooltip_text = "Four times slower"
	slow.toggled.connect(func(on: bool) -> void: arena.speed = 0.25 if on else 1.0)
	row.add_child(slow)
	screen.button(row, "▶ In the game", func() -> void: game_wanted.emit(), "Starts the game with this")
	arena = Arena.new()
	arena.unit = unit
	arena.custom_minimum_size = Vector2(280, 180) * unit
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.ended.connect(func(text: String) -> void: last.text = text)
	add_child(arena)
	last = screen.label(self, "")


## One wave with as many of them as wanted.
func foes(def: EnemyDef) -> Array[Array]:
	var wave := []
	wave.resize(int(how_many.value))
	wave.fill(def)
	return [wave]


func start(def: EnemyDef, numbers: Dictionary) -> void:
	last.text = ""
	arena.start(foes(def), skill.selected, numbers)
