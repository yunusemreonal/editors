@tool
extends VBoxContainer
## Trying something in a fight: who plays, how many enemies, again, slow. Used by the Items and the Enemies screens.

signal restart_wanted
signal game_wanted

const Arena = preload("arena.gd")

var arena: Arena
## Key of EnemyLists.PLAYERS.
var skill := "you"
var _fill_players := Callable()
## Other enemies that fight along: EnemyDef
var others: Array = []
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
	var place := HBoxContainer.new()
	row.add_child(place)
	_fill_players = func() -> void:
		for old in place.get_children():
			old.queue_free()
		if not MadeLists.has(EnemyLists.PLAYERS, skill):
			skill = MadeLists.records(EnemyLists.PLAYERS).keys()[0]
		place.add_child(screen.record_picker(EnemyLists.PLAYERS, skill, func(key: String) -> void:
			skill = key
			restart_wanted.emit()))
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


## The players may have been changed in the Definitions.
func refresh() -> void:
	_fill_players.call()


## One wave with as many of them as wanted.
func foes(def: EnemyDef) -> Array[Array]:
	var wave := []
	wave.resize(int(how_many.value))
	wave.fill(def)
	return [wave + others]


func start(def: EnemyDef, numbers: Dictionary) -> void:
	last.text = ""
	arena.start(foes(def), skill, numbers)
