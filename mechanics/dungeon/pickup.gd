extends Node2D
## Something lying on the floor: a heart, a coin (DungeonLists.PICKUPS), a key or an item. Walking over it picks it up.

## "key", "item", or a key of DungeonLists.PICKUPS.
var kind := "coin"
## For a key: which one, from DungeonLists.LOCKS.
var color := ""
var item: BagItem

var _dungeon: Dungeon
var _age := 0.0
var _rules := {}


func set_up(dungeon: Dungeon, what: String, key := "") -> void:
	_dungeon = dungeon
	kind = what
	color = key
	if not kind in ["key", "item"]:
		_rules = DungeonLists.whole(DungeonLists.PICKUPS, kind)


static func drop_item(dungeon: Dungeon, what: BagItem, at: Vector2) -> void:
	var made := new()
	made.set_up(dungeon, "item")
	made.item = what
	made.position = at
	dungeon.add_child.call_deferred(made)


static func drop(dungeon: Dungeon, what: String, at: Vector2) -> void:
	if not MadeLists.has(DungeonLists.PICKUPS, what):
		return
	var made := new()
	made.set_up(dungeon, what)
	made.position = at
	dungeon.add_child.call_deferred(made)


func _draw() -> void:
	if kind == "item":
		var glow: Color = ItemLists.color_of(item.rarity) if item is GearItem else Color.WHITE
		draw_circle(Vector2.ZERO, 19.0 + sin(_age * 3.0) * 1.5, Color(glow, 0.22))
		if item.icon:
			draw_texture_rect(item.icon, Rect2(-15, -18 - sin(_age * 4.0) * 2.5, 30, 30), false)
		return
	var side: float = 30.0 if kind == "key" else _rules["size"]
	var picture: Texture2D = DungeonLists.lock(color)["key_picture"] if kind == "key" else _rules["picture"]
	if picture:
		# It blinks before it is gone.
		var pale: bool = kind != "key" and _rules["stays"] > 0.0 and _rules["stays"] - _age < 2.0 and fmod(_age, 0.3) < 0.15
		draw_texture_rect(picture, Rect2(-side / 2.0, -side / 2.0 - 3.0 - sin(_age * 4.0) * 2.5, side, side), false, DungeonLists.lock(color)["color"] if kind == "key" else Color(1, 1, 1, 0.3 if pale else 1.0))


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _rules and _rules["stays"] > 0.0 and _age > _rules["stays"]:
		queue_free()
		return
	var hero := _dungeon.player()
	if _age < 0.25 or not visible or hero == null or hero.global_position.distance_to(global_position) > 28.0:
		return
	match kind:
		"item":
			_dungeon.happens("item", Gear.thing(Gear.give(item.id())).name)
		"key":
			_dungeon.take_key(color)
		_:
			if not _take():
				return
	queue_free()


## false: it is not needed now, like a heart with full health.
func _take() -> bool:
	if _rules["changes"]:
		var change := ValueChange.new()
		change.value = _rules["changes"]
		change.amount = DungeonLists.number(_rules, "count", Gear.value)
		if change.value == "health" and change.amount > 0.0 and Game.health >= int(Gear.value("max_health")):
			return false
		_dungeon.change_value(change)
		Game.health = mini(Game.health, int(Gear.value("max_health")))
	Sounds.play(_rules["sound"])
	if _rules["says"]:
		_dungeon.message.emit(_rules["says"])
	return true
