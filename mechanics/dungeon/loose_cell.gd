extends StaticBody2D
## A cell that can turn into something else while the game runs: a wall that breaks, a floor that gives way.
## The room draws it; this is only what is in the way.

var _dungeon: Dungeon
var _view: Node2D
## Its cell in the room and in the dungeon.
var _cell := Vector2i.ZERO
var _place := Vector2i.ZERO
## What it was at the beginning, and what it is now.
var _first := ""
var _now := ""
var _shape := CollisionShape2D.new()
## Seconds until it gives way; -1: nobody has stepped on it.
var _gives_way := -1.0
var _comes_back := 0.0


func set_up(dungeon: Dungeon, view: Node2D, cell: Vector2i, place: Vector2i, key: String) -> void:
	_dungeon = dungeon
	_view = view
	_cell = cell
	_place = place
	_first = key
	position = Dungeon.middle(place)
	var box := RectangleShape2D.new()
	box.size = Vector2(DungeonRoom.CELL, DungeonRoom.CELL)
	_shape.shape = box
	add_child(_shape)
	_become(key)


func _become(key: String) -> void:
	_now = key
	var rules := DungeonLists.cell(key)
	_dungeon.cell_changed(_place, key)
	collision_layer = Dungeon.layer_of(rules)
	if rules["breaks"] != "never":
		add_to_group("breakable")
	elif is_in_group("breakable"):
		remove_from_group("breakable")
	set_physics_process(rules["crumbles"] > 0.0 or key != _first and DungeonLists.cell(_first)["returns"] > 0.0)


func _change(key: String) -> void:
	_become(key)
	_view.shakes.erase(_cell)
	_gives_way = -1.0
	if key == _first:
		_view.now.erase(_cell)
	else:
		_view.now[_cell] = key
		_comes_back = DungeonLists.cell(_first)["returns"]
	_view.find_traps()
	_view.queue_redraw()


## Hit by the weapon ("weapon") or by an explosion ("blast").
func break_it(by := "weapon") -> void:
	var rules := DungeonLists.cell(_now)
	if not _view.seen or not rules["breaks"] in [by, "both"]:
		return
	_change(rules["becomes"])
	Sounds.play(rules["sound"])


func _physics_process(delta: float) -> void:
	var rules := DungeonLists.cell(_now)
	if _now != _first:
		_comes_back -= delta
		if _comes_back <= 0.0 and DungeonLists.cell(_first)["returns"] > 0.0 and not _dungeon.is_somebody_at(_place):
			_change(_first)
		return
	if rules["crumbles"] <= 0.0:
		return
	if _gives_way < 0.0:
		if _dungeon.is_somebody_at(_place):
			_gives_way = rules["crumbles"]
			_view.shakes[_cell] = true
			Sounds.play(rules["sound"])
		return
	_gives_way -= delta
	if _gives_way <= 0.0:
		_change(rules["becomes"])
