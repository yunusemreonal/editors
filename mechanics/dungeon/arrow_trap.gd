extends Node2D
## A hole in the wall that shoots an arrow again and again. How strong and fast is in game/values.gd.

const Shot := preload("res://mechanics/enemies/shot.gd")
const ARROW := preload("pictures/arrow.svg")

var thing: DungeonThing

var _dungeon: Dungeon
var _room := -1
var _way := Vector2i.DOWN
var _wait := 0.0


func set_up(dungeon: Dungeon, what: DungeonThing, room: int) -> void:
	_dungeon = dungeon
	thing = what
	_room = room
	_way = dungeon.plan.rooms[room].arrow_way(what.at)
	z_index = -7
	_wait = rest() * 0.5


func rest() -> float:
	return thing.seconds if thing.seconds > 0.0 else 1.5


func _physics_process(delta: float) -> void:
	# Only while the player is in the room.
	if _dungeon.here != _room or _way == Vector2i.ZERO:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += rest()
	var attack := EnemyAttack.new()
	attack.kind = EnemyAttack.Kind.SHOT
	attack.damage = Gear.value("arrow_damage")
	attack.shot_speed = Gear.value("arrow_speed")
	attack.shot_size = 6.0
	attack.shot_picture = ARROW
	attack.reach = 3000.0
	var shot := Shot.new()
	shot.set_up(_dungeon, attack, Vector2(_way))
	shot.position = position + Vector2(_way) * (DungeonRoom.CELL / 2.0 + 4.0)
	_dungeon.add_child(shot)
	Sounds.play("arrow")


func _draw() -> void:
	DungeonPainter.draw_arrows(self, Vector2.ZERO, DungeonRoom.CELL, _way)
