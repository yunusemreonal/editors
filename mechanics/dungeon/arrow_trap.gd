extends Node2D
## Shoots again and again: a hole in the wall, a statue. How strong and fast is said by its kind.

const Light := preload("dungeon_light.gd")

var thing: DungeonThing

var _dungeon: Dungeon
var _room := -1
## Out of its wall; ZERO: it stands on the floor and shoots at the player.
var _way := Vector2i.ZERO
var _in_wall := false
var _wait := 0.0


func set_up(dungeon: Dungeon, what: DungeonThing, room: int) -> void:
	_dungeon = dungeon
	thing = what
	_room = room
	_in_wall = dungeon.plan.rooms[room].cell(what.at) == DungeonRoom.WALL
	if _in_wall:
		_way = dungeon.plan.rooms[room].arrow_way(what.at)
	z_index = -7
	_wait = thing.rest() * 0.5
	var light := Light.of(thing.rules(), dungeon.look_of(room))
	if light:
		add_child(light)
	if not _in_wall and thing.is_solid():
		_dungeon.put_in_the_way(self, dungeon.plan.places[room].at + what.at)


func _physics_process(delta: float) -> void:
	# Only while the player is in the room.
	if _dungeon.here != _room or _in_wall and _way == Vector2i.ZERO:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += thing.rest()
	var rules := thing.rules()
	var hero := _dungeon.player()
	var facing := Vector2(_way) if _in_wall else global_position.direction_to(hero.global_position) if hero else Vector2.DOWN
	for way in FightShot.ways(facing, int(rules["shots"]), rules["spread"]):
		var shot := FightShot.new()
		shot.what = "Arrow trap" if thing.kind == "arrows" else thing.title()
		shot.damage = DungeonLists.number(rules, "damage", Gear.value)
		shot.speed = DungeonLists.number(rules, "speed", Gear.value)
		shot.kind = rules["kind"]
		shot.effect = rules["effect"]
		shot.size = rules["shot_size"]
		shot.turns = rules["homing"]
		shot.bounces = int(rules["bounces"])
		shot.picture = rules["shot"]
		shot.reach = rules["range"]
		shot.counts_as_hit = false
		_dungeon.fight.shoot(shot, position + way * (DungeonRoom.CELL / 2.0 + 4.0), way)
	Sounds.play(rules["sound"])


func _draw() -> void:
	DungeonPainter.draw_kind(self, thing, Vector2.ZERO, DungeonRoom.CELL, _in_wall, _way)
