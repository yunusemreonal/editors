extends Node2D
## Something an enemy shot. It flies straight on until it hits the player or a wall, or has gone far enough.

var _dungeon: Dungeon
var _attack: EnemyAttack
var _way := Vector2.RIGHT
var _gone := 0.0


func set_up(dungeon: Dungeon, attack: EnemyAttack, way: Vector2) -> void:
	_dungeon = dungeon
	_attack = attack
	_way = way
	rotation = way.angle()


func _physics_process(delta: float) -> void:
	position += _way * _attack.shot_speed * delta
	_gone += _attack.shot_speed * delta
	var hero := _dungeon.player()
	if hero and hero.brain.health > 0 and position.distance_to(_dungeon.to_local(hero.global_position)) < _attack.shot_size + hero.brain.body:
		# A dodging player lets it fly past.
		if hero.brain.state != HeroBrain.State.DODGE:
			hero.hurt(_attack.damage, _way * _attack.push)
			queue_free()
	elif _gone > _attack.reach or _dungeon.is_blocked(position):
		queue_free()


func _draw() -> void:
	draw_shot(self, _attack, Vector2.ZERO)


## Also used by the trial in the editor.
static func draw_shot(on: CanvasItem, attack: EnemyAttack, at: Vector2, zoom := 1.0) -> void:
	if attack.shot_picture:
		var tall := attack.shot_size * 2.0 * zoom
		var side := attack.shot_picture.get_size() * tall / attack.shot_picture.get_height()
		on.draw_texture_rect(attack.shot_picture, Rect2(at - side / 2.0, side), false)
	else:
		on.draw_circle(at, attack.shot_size * zoom, Color("#2b2130"))
		on.draw_circle(at, attack.shot_size * zoom * 0.72, Color("#f7a63b"))
