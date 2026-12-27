extends Node2D
## Something lying on the floor: a heart, a coin, a key or an item. Walking over it picks it up.

const PICTURES := {
	"heart": preload("res://mechanics/dungeon/pictures/heart.svg"),
	"coin": preload("res://mechanics/dungeon/pictures/coin.svg"),
	"key": preload("pictures/key.svg"),
}

var kind := "coin"
var color := 0
var item: BagItem

var _dungeon: Dungeon
var _age := 0.0


func set_up(dungeon: Dungeon, what: String, key := 0) -> void:
	_dungeon = dungeon
	kind = what
	color = key


static func drop_item(dungeon: Dungeon, what: BagItem, at: Vector2) -> void:
	var made := new()
	made.set_up(dungeon, "item")
	made.item = what
	made.position = at
	dungeon.add_child.call_deferred(made)


static func drop(dungeon: Dungeon, what: String, at: Vector2) -> void:
	var made := new()
	made.set_up(dungeon, what)
	made.position = at
	dungeon.add_child.call_deferred(made)


func _draw() -> void:
	if kind == "item":
		var glow: Color = Game.rarities.get(item.rarity, Color.WHITE) if item is GearItem else Color.WHITE
		draw_circle(Vector2.ZERO, 19.0 + sin(_age * 3.0) * 1.5, Color(glow, 0.22))
		if item.icon:
			draw_texture_rect(item.icon, Rect2(-15, -18 - sin(_age * 4.0) * 2.5, 30, 30), false)
		return
	var side := 30.0 if kind == "key" else 22.0
	draw_texture_rect(PICTURES[kind], Rect2(-side / 2.0, -side / 2.0 - 3.0 - sin(_age * 4.0) * 2.5, side, side), false, DungeonPlace.KEY_COLORS[color] if kind == "key" else Color.WHITE)


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	var hero := _dungeon.player()
	if _age < 0.25 or not visible or hero == null or hero.global_position.distance_to(global_position) > 28.0:
		return
	match kind:
		"heart":
			if Game.health >= int(Gear.value("max_health")):
				return
			Game.health = mini(Game.health + int(Gear.value("heart_health")), int(Gear.value("max_health")))
			Sounds.play("heart")
		"coin":
			Game.coins += 1
			Sounds.play("coin")
		"item":
			_dungeon.message.emit(Gear.thing(Gear.give(item.id())).name)
			Sounds.play("item")
		"key":
			_dungeon.take_key(color)
	queue_free()
