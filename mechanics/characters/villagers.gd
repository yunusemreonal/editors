class_name Villagers
extends Node2D
## Brings the characters into the scene: whoever is at a place of this scene now stands or walks here.
## One in each scene with Place nodes. What everybody does is written in the Characters screen.

const GROUP := "villagers"

## What a character looks like and does in the scene.
@export_file("*.tscn") var villager := "res://mechanics/characters/villager.tscn"
## The part of the scene they walk in.
@export var area := Rect2(0, 0, 1152, 648)
## Room they need while walking around walls.
@export var body_radius := 14.0
@export var step := 16.0

var _grid := AStarGrid2D.new()
var _places := {}
var _here := {}
var _following := {}
## Several at one place stand next to each other.
var _seat := {}


func _ready() -> void:
	add_to_group(GROUP)
	y_sort_enabled = true
	var scene := owner.scene_file_path if owner else ""
	for place: Node2D in get_tree().get_nodes_in_group(Place.GROUP):
		if owner == null or owner.is_ancestor_of(place):
			_places[Place.key_of(scene, place.name)] = place.global_position
	set_process(false)
	# Walls can be asked about only after the first physics frame.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_look_around()
	put_everybody()
	Clock.slept.connect(put_everybody)
	Game.loaded.connect(func(_slot: int) -> void: put_everybody())
	set_process(true)


## Everybody where they should be at this hour, without walking there from where they were.
func put_everybody() -> void:
	for key: String in _here:
		_here[key].leave()
	_here.clear()
	_following.clear()
	for key in CharacterDef.all():
		_update(key, true)


func _process(_delta: float) -> void:
	for key in CharacterDef.all():
		_update(key, false)


func find(key: String) -> Node2D:
	return _here.get(key)


func _update(key: String, first: bool) -> void:
	var stop: DayStop = People.stop_of(key)
	if not first and _following.get(key) == stop:
		return
	_following[key] = stop
	var node: Node2D = _here.get(key)
	if stop == null or not _places.has(stop.place):
		if node:
			_here.erase(key)
			node.leave()
		return
	var to: Vector2 = _places[stop.place] + Vector2(_free_seat(key, stop.place) * 36.0, 0.0)
	if node == null:
		node = load(villager).instantiate()
		node.character = key
		add_child(node)
		_here[key] = node
		node.global_position = to
		var before := People.stop_before(key)
		if first and before and _places.has(before.place):
			# The player came in while they were on their way.
			node.global_position = _places[before.place]
			node.walk(path(node.global_position, to), stop)
			node.hurry(People.minutes_at_stop(key) / maxf(Game.minutes_per_second, 0.01))
		else:
			node.arrive(stop)
	else:
		node.walk(path(node.global_position, to), stop)


## 0: exactly at the place, then 1, -1, 2, -2...
func _free_seat(key: String, place: String) -> int:
	var taken := []
	for other: String in _here:
		var its: DayStop = _following.get(other)
		if other != key and its and its.place == place and not its.inside:
			taken.append(_seat.get(other, 0))
	var seat := 0
	while seat in taken:
		seat = -seat if seat > 0 else 1 - seat
	_seat[key] = seat
	return seat


## Finds out where the walls are.
func _look_around() -> void:
	_grid.region = Rect2i(Vector2i((area.position / step).floor()), Vector2i((area.size / step).ceil()))
	_grid.cell_size = Vector2(step, step)
	_grid.offset = Vector2(step, step) * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	var question := PhysicsShapeQueryParameters2D.new()
	question.shape = circle
	var space := get_world_2d().direct_space_state
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			var cell := Vector2i(x, y)
			question.transform = Transform2D(0.0, _grid.get_point_position(cell))
			for hit in space.intersect_shape(question):
				# Those who move are no walls.
				if hit["collider"] is StaticBody2D and not hit["collider"] is AnimatableBody2D or hit["collider"] is TileMapLayer:
					_grid.set_point_solid(cell)
					break


func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := _free_cell(from)
	var end := _free_cell(to)
	var result := _grid.get_point_path(start, end)
	if result.is_empty():
		push_warning("There is no way from %s to %s in %s." % [from, to, owner.name if owner else name])
	# The first point is behind them; the last step goes exactly to the place.
	if result.size() > 1:
		result.remove_at(0)
	result.append(to)
	return result


func _free_cell(point: Vector2) -> Vector2i:
	var cell := Vector2i((point / step).floor()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	for ring in 12:
		var best := Vector2i.MAX
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var other := cell + Vector2i(x, y)
				if _grid.is_in_boundsv(other) and not _grid.is_point_solid(other) \
						and (best == Vector2i.MAX or (other - cell).length_squared() < (best - cell).length_squared()):
					best = other
		if best != Vector2i.MAX:
			return best
	return cell
