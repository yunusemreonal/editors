extends CharacterBody2D
## An enemy in the game. What it does is decided by EnemyBrain, with the numbers of its file in res://enemies/;
## who hurts whom is worked out by the Fight of the dungeon.

signal died

const Pickup := preload("res://mechanics/dungeon/pickup.gd")

var brain: EnemyBrain

var _dungeon: Dungeon
var _awake := false
var _steps := 0.0
var _flash := 0.0
## The health it had a moment ago.
var _health := 0
var _way := Vector2.ZERO
var _way_age := 1.0

@onready var _picture: Sprite2D = $Picture
@onready var _shape: Node2D = $Attack
@onready var _voice: AudioStreamPlayer2D = $Voice


func set_up(dungeon: Dungeon, def: EnemyDef, _room: int) -> void:
	_dungeon = dungeon
	brain = EnemyBrain.new(def)
	brain.sees = dungeon.sees
	brain.way_to = _way_to
	brain.dies.connect(_die)
	brain.attack_begins.connect(_on_attack)
	brain.phase_begins.connect(_on_phase)


func _on_attack(_who: EnemyBrain, attack: EnemyAttack) -> void:
	_say(attack.sound)


func _on_phase(_who: EnemyBrain, phase: EnemyPhase) -> void:
	_say(phase.sound)


func _say(sound: AudioStream) -> void:
	if sound:
		_voice.stream = sound
		_voice.play()


func _ready() -> void:
	add_to_group("enemies")
	visible = false
	collision_mask = Dungeon.WALLS | (0 if brain.def.flies else Dungeon.PITS)
	# Large ones still fit through a door.
	var circle := CircleShape2D.new()
	circle.radius = minf(brain.def.body, 20.0)
	$Shape.shape = circle
	brain.at = position
	brain._home = position
	_health = brain.health
	_picture.texture = brain.def.picture
	_shape.draw.connect(_draw_attack)


## The player came into its room.
func wake() -> void:
	if not _awake and not is_dead():
		_awake = true
		visible = true
		_dungeon.fight.join(brain)
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


func is_dead() -> bool:
	return brain.state == EnemyBrain.State.DEAD


func body() -> float:
	return brain.def.body


func _physics_process(delta: float) -> void:
	if not _awake or is_dead():
		return
	var hero := _dungeon.player()
	if hero == null:
		return
	_way_age += delta
	brain.at = position
	brain.step(delta, _dungeon.to_local(hero.global_position), hero.brain.body, hero.brain.health > 0)
	velocity = brain.velocity
	move_and_slide()
	brain.at = position
	_flash = maxf(_flash - delta, 0.0)
	if brain.health < _health:
		_flash = 0.1
	_health = brain.health
	_show(delta)


## Looking for a way is slow; a few times per second is enough.
func _way_to(from: Vector2, to: Vector2) -> Vector2:
	if _way_age > 0.2 or from.distance_to(_way) < 6.0:
		_way_age = 0.0
		_way = _dungeon.way_to(from, to, brain.def.flies)
	return _way


func _show(delta: float) -> void:
	var def := brain.def
	_picture.texture = brain.picture()
	if _picture.texture:
		var size := def.tall / _picture.texture.get_height()
		_steps += delta * (12.0 if velocity.length() > 8.0 or def.flies else 0.0)
		var squash := 0.08 * brain.readiness()
		_picture.scale = Vector2(size * (1.0 + squash), size * (1.0 - squash))
		_picture.position.y = def.body * 0.8 - def.tall / 2.0 - absf(sin(_steps)) * 3.0 - (10.0 if def.flies else 0.0) - brain.height() * 70.0
		_picture.flip_h = brain.facing.x < 0.0
	_picture.self_modulate = Color(3, 3, 3) if _flash > 0.0 else FightPainter.tint(brain.effects)
	if brain.state == EnemyBrain.State.CHANGES:
		_picture.self_modulate = Color(1.8, 1.2, 1.2) if fmod(brain.time, 0.2) < 0.1 else Color.WHITE
	_shape.queue_redraw()
	queue_redraw()


func _draw() -> void:
	FightPainter.shield(self, brain, Vector2.ZERO)
	FightPainter.effects(self, brain.effects, Vector2(0, brain.def.body * 0.8), brain.def.body, brain.def.tall)
	# Its health, once it has been hit. A boss has a large bar at the top of the screen.
	if brain.def.is_boss or brain.health >= brain.def.health or is_dead():
		return
	var wide := maxf(brain.def.body * 2.2, 30.0)
	var box := Rect2(-wide / 2.0, brain.def.body * 0.8 - brain.def.tall - 12.0, wide, 5.0)
	draw_rect(box.grow(1.5), Color("#2b2130"))
	draw_rect(Rect2(box.position, Vector2(wide * brain.health / brain.def.health, 5.0)), Color("#e0564b"))


func _draw_attack() -> void:
	if brain.attack and brain.state in [EnemyBrain.State.READY, EnemyBrain.State.HIT]:
		AttackPainter.draw(_shape, brain.attack, Vector2.ZERO, brain.facing, brain.def.body, brain.readiness(), brain.state == EnemyBrain.State.HIT)
		if brain.is_in_air():
			FightPainter.place(_shape, brain.goal - brain.at, brain.attack.reach, clampf(brain.time / maxf(brain.attack.hit_time, 0.01), 0.0, 1.0), AttackPainter.RED)


## Hurt by the player in another way than by a strike.
func hurt(damage: int, push: Vector2) -> void:
	if _awake:
		_dungeon.fight.hurt_foe(brain, damage, "", push)


func _exit_tree() -> void:
	if _dungeon and _dungeon.fight:
		_dungeon.fight.leave(brain)


func _die(_who: EnemyBrain) -> void:
	Sounds.play("enemy_dies")
	_dungeon.fight.leave(brain)
	remove_from_group("enemies")
	collision_layer = 0
	_shape.visible = false
	queue_redraw()
	for i in randi_range(brain.def.coins_from, maxi(brain.def.coins_to, brain.def.coins_from)):
		Pickup.drop(_dungeon, "coin", position + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 18.0))
	if randf() < brain.def.heart_chance:
		Pickup.drop(_dungeon, "heart", position)
	for drop: ItemDrop in brain.def.drops:
		var item := BagItem.read(drop.item) if drop and randf() < drop.chance else null
		if item:
			Pickup.drop_item(_dungeon, item, position + Vector2.from_angle(randf() * TAU) * 14.0)
	died.emit()
	var tween := create_tween().set_parallel()
	tween.tween_property(_picture, "scale", _picture.scale * Vector2(1.3, 0.2), 0.2)
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)
