extends CharacterBody2D
## The player. WASD or arrows: walk. Left mouse or J: sword. Right mouse, Space or K: dodge.
## Its numbers are in game/values.gd; edit them in game/values.tscn. What it wears changes them (mechanics/items/gear.gd).

const SWORD := preload("res://mechanics/hero/sword.svg")

var brain: HeroBrain

var _steps := 0.0

@onready var _picture: Sprite2D = $Picture
@onready var _sword: Node2D = $Sword


## Already here, because the dungeon looks for the player while the scene is still being built.
func _enter_tree() -> void:
	add_to_group("player")
	brain = HeroBrain.new(Gear.value)
	brain.blocked.connect(func() -> void: Sounds.play("block"))
	brain.at = position


func _ready() -> void:
	_sword.draw.connect(_draw_sword)


## A new dungeon begins.
func arrived() -> void:
	brain.at = position
	$Camera.reset_smoothing()


func _physics_process(delta: float) -> void:
	# The numbers may have been changed by an item or a chest, or by hand while the game runs.
	for key: String in HeroBrain.NUMBERS:
		brain.numbers[key] = float(Gear.value(key))
	brain.health = Game.health
	brain.at = position
	var way := Vector2(
		float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT)),
		float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP))).limit_length() if brain.health > 0 else Vector2.ZERO
	brain.step(delta, way)
	velocity = brain.velocity
	move_and_slide()
	brain.at = position
	if brain.state == HeroBrain.State.SWING:
		_strike()
	_show(delta, way)


static func _down(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)


func _unhandled_input(event: InputEvent) -> void:
	if brain.health <= 0 or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			swing(get_global_mouse_position() - global_position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			dodge()
	elif event is InputEventKey:
		if event.physical_keycode == KEY_J:
			swing(Vector2.ZERO)
		elif event.physical_keycode in [KEY_K, KEY_SPACE]:
			dodge()


func swing(way: Vector2) -> void:
	if brain.swing(way):
		Sounds.play("sword")


func dodge() -> void:
	if brain.dodge(velocity):
		Sounds.play("dodge")


func _strike() -> void:
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		if not brain.struck.has(enemy) and enemy.visible and brain.sword_touches(enemy.position, enemy.body()):
			brain.struck.append(enemy)
			enemy.hurt(brain.strike(), position.direction_to(enemy.position) * brain.numbers["sword_push"])
	for pot: Node2D in get_tree().get_nodes_in_group("breakable"):
		if pot.visible and brain.sword_touches(pot.position, 14.0):
			pot.break_it()


## push: how far, in pixels.
func hurt(damage: int, push := Vector2.ZERO) -> void:
	if brain.hurt(damage, push):
		Game.health = brain.health
		Sounds.play("player_hurt")


func _show(delta: float, way: Vector2) -> void:
	_steps = _steps + delta * 14.0 if way else 0.0
	_picture.position.y = -20.0 - absf(sin(_steps)) * 4.0
	if absf(brain.facing.x) > 0.1:
		_picture.flip_h = brain.facing.x < 0.0
	_picture.rotation = 0.0
	if brain.state == HeroBrain.State.DODGE:
		_picture.rotation = brain.time / maxf(brain.numbers["dodge_time"], 0.01) * TAU * (-1.0 if _picture.flip_h else 1.0)
	elif brain.health <= 0:
		_picture.rotation = PI / 2.0
	var blinks := brain.is_safe() and brain.state != HeroBrain.State.DODGE and brain.health > 0
	_picture.modulate.a = 0.4 if blinks and fmod(brain.time, 0.16) < 0.08 else 1.0
	_sword.queue_redraw()


func _draw_sword() -> void:
	var held := Gear.held()
	draw_sword_on(_sword, brain, Vector2.ZERO, 1.0, held if held else SWORD)


## Also used by the trial in the editor.
static func draw_sword_on(on: CanvasItem, who: HeroBrain, at: Vector2, zoom := 1.0, picture: Texture2D = SWORD) -> void:
	if who.state != HeroBrain.State.SWING:
		return
	var wide := deg_to_rad(who.numbers["sword_angle"])
	var done := clampf(who.time / maxf(who.numbers["sword_time"], 0.01), 0.0, 1.0)
	var from := who.facing.angle() - wide / 2.0
	var reach: float = who.numbers["sword_reach"] * zoom
	if done > 0.03:
		on.draw_arc(at, reach * 0.8, from, from + wide * done, 24, Color(1, 1, 1, 0.35), reach * 0.36)
	on.draw_set_transform(at, from + wide * done + PI / 2.0)
	var tall := reach * 0.85
	on.draw_texture_rect(picture, Rect2(-tall / 6.0, -reach, tall / 3.0, tall), false)
	on.draw_set_transform(Vector2.ZERO)
