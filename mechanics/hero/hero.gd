extends CharacterBody2D
## The player. WASD or arrows: walk. Left mouse or J: strike, hold for the charged move of the weapon.
## Right mouse, Space or K: dodge. Its strikes land in the Fight of the dungeon.
## Its numbers are in game/values.gd; edit them in game/values.tscn. What it wears changes them (mechanics/items/gear.gd).

var brain: HeroBrain
## Set by the dungeon.
var fight: Fight
## Set by the dungeon: it knows what the floor does.
var dungeon: Dungeon

var _steps := 0.0
var _held_by_key := false
## How it moved a moment ago, for slippery floors.
var _glide := Vector2.ZERO

@onready var _picture: Sprite2D = $Picture
@onready var _sword: Node2D = $Sword


## Already here, because the dungeon looks for the player while the scene is still being built.
func _enter_tree() -> void:
	add_to_group("player")
	brain = HeroBrain.new(Gear.value)
	brain.hurt_by.connect(func(_damage: int) -> void:
		Game.health = brain.health
		Sounds.play("player_hurt"))
	brain.healed.connect(func(_health: int) -> void:
		Game.health = brain.health
		Sounds.play("heart"))
	brain.at = position


func _ready() -> void:
	_sword.draw.connect(_draw_sword)


## A new dungeon begins.
## at_once: the picture does not glide there.
func arrived(at_once := true) -> void:
	brain.at = position
	_glide = Vector2.ZERO
	if at_once:
		$Camera.reset_smoothing()


func _physics_process(delta: float) -> void:
	# The numbers may have been changed by an item or a chest, or by hand while the game runs.
	for key: String in HeroBrain.NUMBERS:
		brain.numbers[key] = float(Gear.value(key))
	brain.kit = Gear.kit()
	brain.health = Game.health
	brain.at = position
	var way := Vector2(
		float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT)),
		float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP))).limit_length() if brain.health > 0 else Vector2.ZERO
	brain.step(delta, way)
	velocity = brain.velocity
	if dungeon and brain.state != HeroBrain.State.DODGE:
		velocity = dungeon.walk_on(brain.velocity, _glide, position, delta)
	_glide = velocity
	move_and_slide()
	brain.at = position
	if brain.state == HeroBrain.State.SWING:
		_break_pots()
	if brain.is_holding:
		if _held_by_key:
			brain.is_holding = brain.is_holding and brain.health > 0
		elif brain.charge > 0.1:
			brain.facing = (get_global_mouse_position() - global_position).normalized()
	_show(delta, way)


static func _down(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)


func _unhandled_input(event: InputEvent) -> void:
	if brain.health <= 0 or event.is_echo():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_press(event.pressed, get_global_mouse_position() - global_position, false)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			dodge()
	elif event is InputEventKey:
		if event.physical_keycode == KEY_J:
			_press(event.pressed, Vector2.ZERO, true)
		elif event.physical_keycode in [KEY_K, KEY_SPACE] and event.pressed:
			dodge()


func _press(down: bool, way: Vector2, by_key: bool) -> void:
	_held_by_key = by_key
	if down:
		swing(way)
		brain.is_holding = true
	elif brain.let_go(way):
		Sounds.play("sword")


func swing(way: Vector2) -> void:
	if brain.swing(way):
		Sounds.play("sword")


func dodge() -> void:
	if brain.dodge(velocity):
		Sounds.play("dodge")


func _break_pots() -> void:
	for pot: Node2D in get_tree().get_nodes_in_group("breakable"):
		if pot.visible and brain.sword_touches(pot.position, 14.0):
			pot.break_it()


## By something that is no enemy: spikes, traps. push: how far, in pixels.
func hurt(damage: int, push := Vector2.ZERO) -> void:
	if fight:
		fight.hurt_hero(damage, "", push, "Traps")
	else:
		brain.hurt(damage, push)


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
	_picture.modulate = FightPainter.tint(brain.effects)
	_picture.modulate.a = 0.4 if blinks and fmod(Time.get_ticks_msec() / 1000.0, 0.16) < 0.08 else 1.0
	_sword.queue_redraw()


func _draw_sword() -> void:
	FightPainter.weapon(_sword, brain, Vector2.ZERO)
	FightPainter.effects(_sword, brain.effects, Vector2(0, 19), 14.0, 46.0)
