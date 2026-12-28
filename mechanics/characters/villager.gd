extends AnimatableBody2D
## A character in the scene. Made by the Villagers node; the picture comes from the Characters screen,
## the words from the Talks screen.

@export var walk_speed := 75.0

var character := ""
var stop: DayStop

var _path := PackedVector2Array()
var _steps := 0.0
var _near := false
## Seconds until it walks to another spot around its place.
var _idle := 0.0
var _home := Vector2.ZERO
var _strolls := false

@onready var _picture: Sprite2D = $Picture
@onready var _mark: Label = $Mark
@onready var _hint: Label = $Hint
@onready var _doing: Label = $Doing


func _ready() -> void:
	add_to_group("can_use")
	var def := CharacterDef.read(character)
	if def and def.walk_speed > 0.0:
		walk_speed = def.walk_speed
	_dress()
	show_hint(false)


## The figure for today's plan and season.
func _dress() -> void:
	var def := CharacterDef.read(character)
	var figure := def.figure(People.plan_of(character), Clock.season()) if def else null
	if figure and figure != _picture.texture:
		_picture.texture = figure
		# The feet stand on the place.
		_picture.offset.y = -figure.get_height() / 2.0 + 6.0


## Does it talk, or take gifts, now? what: "talk" or "gift"
func can(what: String) -> bool:
	return visible and (is_walking() and not _strolls or People.can(character, what))


func walk(path: PackedVector2Array, to: DayStop) -> void:
	_show_body(true)
	_dress()
	stop = to
	_path = path
	_strolls = false


## At the place.
func arrive(at: DayStop) -> void:
	if not _strolls:
		_home = global_position
	stop = at
	_path.clear()
	_strolls = false
	_idle = randf_range(1.5, 5.0)
	_dress()
	_show_body(not at.inside)
	if at.looks in [1, 2]:
		_picture.flip_h = at.looks == 1


## Goes on as far as it would have in these seconds.
func hurry(seconds: float) -> void:
	_go(walk_speed * (stop.pace / 100.0 if stop else 1.0) * seconds)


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
		_go(walk_speed * (stop.pace / 100.0 if stop else 1.0) * (0.6 if _strolls else 1.0) * delta)
	else:
		_steps = 0.0
		_wait_here(delta)
	_picture.position.y = -absf(sin(_steps)) * 4.0
	var news := {} if Talk.running or not can("talk") else Talk.mark(character)
	var def := CharacterDef.read(character)
	_mark.visible = news.get("text", "") != "" and not (def and def.kind and not MadeLists.value(CharacterLists.KINDS, def.kind, "mark"))
	if _mark.visible:
		_mark.text = news["text"]
		_mark.add_theme_color_override("font_color", news["color"])
	_doing.visible = _near and (not is_walking() or _strolls) and stop != null and stop.words() != ""
	if stop:
		_doing.text = stop.words()


func _wait_here(delta: float) -> void:
	if stop == null or Talk.running:
		return
	if stop.looks == 3:
		_face_player()
	if stop.wander() > 0.0 and not _near:
		_idle -= delta
		if _idle <= 0.0:
			_idle = randf_range(1.5, 5.0)
			var spot := _home + Vector2.from_angle(randf() * TAU) * randf() * stop.wander()
			_path = get_parent().path(global_position, spot)
			_strolls = true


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
	_hint.visible = on and can("talk")
	if on:
		_hint.text = CharacterLists.text("hint" if can("gift") else "hint_talk")


func use() -> void:
	if can("talk"):
		_face_player()
		Talk.with(character)


func gift() -> void:
	if can("gift"):
		_face_player()
		People.offer(character)


func _face_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		_picture.flip_h = player.global_position.x < global_position.x
