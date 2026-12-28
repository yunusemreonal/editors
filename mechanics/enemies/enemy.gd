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
var _glide := Vector2.ZERO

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
	brain.appears.connect(_on_appears)
	brain.turns_into.connect(_on_turned)


func _on_attack(_who: EnemyBrain, attack: EnemyAttack) -> void:
	_say(attack.sound)


func _on_phase(_who: EnemyBrain, phase: EnemyPhase) -> void:
	_say(phase.sound)


## It is at another place at once.
func _on_appears(_who: EnemyBrain, _from: Vector2) -> void:
	position = brain.at
	_way_age = 1.0


func _on_turned(_who: EnemyBrain) -> void:
	_health = brain.health
	_fit_shape()


func _say(sound: AudioStream) -> void:
	if sound:
		_voice.stream = sound
		_voice.play()


func _ready() -> void:
	add_to_group("enemies")
	visible = false
	_fit_shape()
	brain.at = position
	brain._home = position
	_health = brain.health
	_picture.texture = brain.def.picture
	_shape.draw.connect(_draw_attack)


func _fit_shape() -> void:
	collision_mask = Dungeon.WALLS | (0 if brain.def.flies else Dungeon.PITS | Dungeon.HOLES)
	# Large ones still fit through a door.
	var circle := CircleShape2D.new()
	circle.radius = minf(brain.def.body, 20.0)
	$Shape.shape = circle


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
	if not brain.def.flies:
		velocity = _dungeon.walk_on(brain.velocity, _glide, position, delta)
	_glide = velocity
	move_and_slide()
	brain.at = position
	_flash = maxf(_flash - delta, 0.0)
	if brain.health < _health:
		_flash = 0.1
		if brain.def.sound_hurt:
			_say(brain.def.sound_hurt)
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
		var size := def.high() / _picture.texture.get_height()
		_steps += delta * (12.0 if velocity.length() > 8.0 or def.flies else 0.0)
		var squash := 0.08 * brain.readiness()
		_picture.scale = Vector2(size * (1.0 + squash), size * (1.0 - squash))
		_picture.position.y = def.body * 0.8 - def.high() / 2.0 - absf(sin(_steps)) * def.hop - (def.lift if def.flies else 0.0) - brain.height()
		_picture.flip_h = brain.facing.x < 0.0
	_picture.self_modulate = Color(3, 3, 3) if _flash > 0.0 else FightPainter.tint(brain.effects) * brain.tint()
	if brain.state == EnemyBrain.State.CHANGES:
		_picture.self_modulate = Color(1.8, 1.2, 1.2) if fmod(brain.time, 0.2) < 0.1 else Color.WHITE
	_shape.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var feet := Vector2(0, brain.def.body * 0.8)
	if not is_dead() and not (brain.is_hidden() and brain.picture() == null):
		FightPainter.aura(self, brain, feet)
	FightPainter.shield(self, brain, Vector2.ZERO)
	FightPainter.effects(self, brain.effects, feet, brain.def.body, brain.def.high())
	FightPainter.health_bar(self, brain, feet)


func _draw_attack() -> void:
	if brain.attack and brain.state in [EnemyBrain.State.READY, EnemyBrain.State.HIT]:
		AttackPainter.draw(_shape, brain.attack, Vector2.ZERO, brain.facing, brain.def.body, brain.readiness(), brain.state == EnemyBrain.State.HIT)
		if brain.is_in_air():
			FightPainter.place(_shape, brain.goal - brain.at, brain.attack.reach, clampf(brain.time / maxf(brain.attack.hit_time, 0.01), 0.0, 1.0), brain.attack.warning_color())


## Hurt by the player in another way than by a strike.
func hurt(damage: int, push: Vector2) -> void:
	if _awake:
		_dungeon.fight.hurt_foe(brain, damage, "", push)


func _exit_tree() -> void:
	if _dungeon and _dungeon.fight:
		_dungeon.fight.leave(brain)


func _die(_who: EnemyBrain) -> void:
	var def := brain.def
	var way := func(key: String) -> Variant: return MadeLists.value(EnemyLists.DEATHS, def.dies, key)
	if def.sound_dies:
		_dungeon.play_at(def.sound_dies, position)
	elif way.call("sound"):
		Sounds.play(way.call("sound"))
	_dungeon.fight.leave(brain)
	remove_from_group("enemies")
	collision_layer = 0
	_shape.visible = false
	queue_redraw()
	for i in roundi(randi_range(def.coins_from, maxi(def.coins_to, def.coins_from)) * def.of_rank("coins")):
		Pickup.drop(_dungeon, "coin", position + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 18.0))
	if randf() < def.heart_chance:
		Pickup.drop(_dungeon, "heart", position)
	for key in ItemDrop.fall(def.drops):
		var item := BagItem.read(key)
		if item:
			Pickup.drop_item(_dungeon, item, position + Vector2.from_angle(randf() * TAU) * 14.0)
	for change in def.changes:
		if change:
			_dungeon.change_value(change)
	died.emit()
	var flash: Color = way.call("color")
	if flash.a > 0.0:
		_dungeon.fight.show({"kind": "blast", "at": position, "radius": def.body * 2.4, "left": 0.35, "color": flash})
	var seconds: float = way.call("seconds")
	var tween := create_tween().set_parallel()
	match way.call("does"):
		"fades":
			tween.tween_property(self, "modulate:a", 0.0, seconds)
		"bursts":
			tween.tween_property(_picture, "scale", _picture.scale * 1.5, seconds)
			tween.tween_property(self, "modulate:a", 0.0, seconds)
		"spins":
			tween.tween_property(_picture, "rotation", TAU * 1.5, seconds)
			tween.tween_property(_picture, "scale", Vector2.ZERO, seconds)
		"falls":
			tween.tween_property(_picture, "rotation", PI / 2.0 * (-1.0 if _picture.flip_h else 1.0), 0.2)
			tween.tween_property(_picture, "position:y", def.body * 0.5, 0.2)
			tween.tween_property(self, "modulate:a", 0.0, minf(seconds, 0.5)).set_delay(maxf(seconds - 0.5, 0.0))
		_:
			tween.tween_property(_picture, "scale", _picture.scale * Vector2(1.3, 0.2), seconds * 0.8)
			tween.tween_property(self, "modulate:a", 0.0, seconds)
	tween.chain().tween_callback(queue_free)
