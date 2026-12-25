extends AnimatableBody2D
## A character in the scene. Made by the Villagers node; the picture comes from the Characters screen,
## the words from the Talks screen.

@export var walk_speed := 75.0

var character := ""
var stop: DayStop

var _path := PackedVector2Array()
var _steps := 0.0
var _near := false

@onready var _picture: Sprite2D = $Picture
@onready var _mark: Label = $Mark
@onready var _hint: Label = $Hint
@onready var _doing: Label = $Doing


func _ready() -> void:
	add_to_group("can_use")
	var def := CharacterDef.read(character)
	if def and def.body:
		_picture.texture = def.body
		# The feet stand on the place.
		_picture.offset.y = -def.body.get_height() / 2.0 + 6.0
	show_hint(false)


func walk(path: PackedVector2Array, to: DayStop) -> void:
	_show_body(true)
	stop = to
	_path = path


## At the place.
func arrive(at: DayStop) -> void:
	stop = at
	_path.clear()
	_show_body(not at.inside)


## Goes on as far as it would have in these seconds.
func hurry(seconds: float) -> void:
	_go(walk_speed * seconds)


func leave() -> void:
	queue_free()


func is_walking() -> bool:
	return not _path.is_empty()


func _show_body(on: bool) -> void:
	visible = on
	collision_layer = 2 if on else 0


func _physics_process(delta: float) -> void:
	# They stand still while the player talks.
	if is_walking() and not Talk.running:
		_steps += delta * 12.0
		_go(walk_speed * delta)
	else:
		_steps = 0.0
	_picture.position.y = -absf(sin(_steps)) * 4.0
	_mark.visible = not Talk.running and Talk.has_news(character)
	_doing.visible = _near and not is_walking() and stop != null and stop.doing != ""
	if stop:
		_doing.text = stop.doing


func _go(far: float) -> void:
	while far > 0.0 and is_walking():
		var way := _path[0] - global_position
		if absf(way.x) > 1.0:
			_picture.flip_h = way.x < 0.0
		if way.length() > far:
			global_position += way.normalized() * far
			return
		far -= way.length()
		global_position = _path[0]
		_path.remove_at(0)
		if _path.is_empty():
			arrive(stop)


# --- What the player can do with them -----------------------------------------


func show_hint(on: bool) -> void:
	_near = on
	_hint.visible = on


func use() -> void:
	_face_player()
	Talk.with(character)


func gift() -> void:
	_face_player()
	People.offer(character)


func _face_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		_picture.flip_h = player.global_position.x < global_position.x
