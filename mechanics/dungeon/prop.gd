extends Node2D
## A chest, pot, torch, sign, picture or the stairs.

const OPEN := preload("pictures/chest_open.svg")
const LIGHT := preload("light.tres")
const Pickup := preload("pickup.gd")
const SIDE := Vector2(DungeonRoom.CELL, DungeonRoom.CELL)

var thing: DungeonThing
## The key in this chest; 0: none.
var key := 0

var _dungeon: Dungeon
var _room := -1
var _on_wall := false
var _done := false
var _is_read := false
var _light: PointLight2D


func set_up(dungeon: Dungeon, what: DungeonThing, room: int, on_wall: bool) -> void:
	_dungeon = dungeon
	thing = what
	_room = room
	_on_wall = on_wall
	if thing.kind == DungeonThing.Kind.STAIRS:
		z_index = -8
	elif thing.kind == DungeonThing.Kind.PICTURE:
		if thing.flat:
			z_index = -8
		if thing.solid:
			var body := StaticBody2D.new()
			body.collision_layer = Dungeon.WALLS
			var shape := CollisionShape2D.new()
			var box := RectangleShape2D.new()
			box.size = SIDE * 0.84
			shape.shape = box
			body.add_child(shape)
			add_child(body)
			dungeon.set_solid(dungeon.plan.places[room].at + what.at)
	elif thing.kind == DungeonThing.Kind.POT:
		add_to_group("breakable")
	elif thing.kind == DungeonThing.Kind.TORCH:
		_light = PointLight2D.new()
		_light.texture = LIGHT
		_light.color = Color(1.0, 0.72, 0.4)
		_light.energy = 0.75
		add_child(_light)


func _draw() -> void:
	if thing.kind == DungeonThing.Kind.PICTURE:
		if thing.picture:
			DungeonPainter.draw_picture(self, thing, Vector2.ZERO, DungeonRoom.CELL)
		return
	var picture := OPEN if _done else DungeonPainter.picture_of(thing.kind, _on_wall)
	draw_texture_rect(picture, Rect2(-SIDE / 2.0, SIDE), false)


func _physics_process(_delta: float) -> void:
	if _light:
		_light.energy = 0.75 + sin(Time.get_ticks_msec() / 90.0 + position.x) * 0.05
		return
	if _done or not visible or thing.kind in [DungeonThing.Kind.POT, DungeonThing.Kind.PICTURE]:
		return
	var hero := _dungeon.player()
	if thing.kind == DungeonThing.Kind.SIGN:
		# Once each time the player comes near.
		var near := hero != null and hero.global_position.distance_to(global_position) < 52.0
		if near and not _is_read:
			_dungeon.message.emit(thing.text)
		_is_read = near
		return
	if hero == null or hero.global_position.distance_to(global_position) > (30.0 if thing.kind == DungeonThing.Kind.CHEST else 18.0):
		return
	if thing.kind == DungeonThing.Kind.STAIRS:
		_dungeon.leave()
	elif not _dungeon.is_fight(_room):
		open()


func open() -> void:
	_done = true
	queue_redraw()
	Sounds.play("chest")
	var texts := PackedStringArray()
	var all := ValueList.list()
	for change in thing.gives:
		if change == null:
			continue
		if change.value.begins_with(ValueList.ITEM):
			var item := change.value.trim_prefix(ValueList.ITEM)
			Gear.give(item, int(change.applied(Gear.count(item))) - Gear.count(item))
		else:
			Game.set(change.value, change.applied(Game.get(change.value)))
		texts.append(ValueList.change_text(change, all))
	Game.health = mini(Game.health, int(Gear.value("max_health")))
	if texts:
		_dungeon.message.emit("   ".join(texts))
	if key:
		_dungeon.take_key(key)


## Hit by the sword.
func break_it() -> void:
	if _done:
		return
	_done = true
	Sounds.play("pot")
	var dice := randf()
	var heart: float = Gear.value("pot_heart_chance")
	if dice < heart:
		Pickup.drop(_dungeon, "heart", position)
	elif dice < heart + float(Gear.value("pot_coin_chance")):
		Pickup.drop(_dungeon, "coin", position)
	queue_free()
