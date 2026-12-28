extends Node2D
## Everything in a room that is no enemy, switch, gate or trap: a chest, pot, torch, sign, picture, portal or the stairs.

const Light := preload("dungeon_light.gd")
const Pickup := preload("pickup.gd")

var thing: DungeonThing
## The key in this chest; "": none.
var key := ""

var _dungeon: Dungeon
var _room := -1
var _on_wall := false
var _rules := {}
var _does := ""
var _done := false
var _is_near := false
## Seconds until it can be used again.
var _rests := 0.0


func set_up(dungeon: Dungeon, what: DungeonThing, room: int, on_wall: bool) -> void:
	_dungeon = dungeon
	thing = what
	_room = room
	_on_wall = on_wall
	_rules = thing.rules()
	_does = thing.does()
	if thing.flat or _rules["flat"]:
		z_index = -8
	if thing.is_solid():
		dungeon.put_in_the_way(self, dungeon.plan.places[room].at + what.at)
	if _does == "breaks":
		add_to_group("breakable")
	var light := Light.of(_rules, dungeon.look_of(room))
	if light:
		add_child(light)
	set_physics_process(_does in ["chest", "sign", "stairs", "carry"])


func _draw() -> void:
	DungeonPainter.draw_kind(self, thing, Vector2.ZERO, DungeonRoom.CELL, _on_wall, Vector2i.ZERO, _done)
	if _does == "chest" and not _done and thing.price() > 0:
		var font := ThemeDB.fallback_font
		var text := str(thing.price())
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string_outline(font, Vector2(-wide / 2.0, 34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color("#2b2130"))
		draw_string(font, Vector2(-wide / 2.0, 34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f2c94c"))


func _physics_process(delta: float) -> void:
	if _rests > 0.0:
		_rests -= delta
		if _rests <= 0.0:
			_done = false
			queue_redraw()
	if _done or not visible:
		return
	var hero := _dungeon.player()
	# Somebody has to stand beside what is in the way.
	var far: float = _rules["near"] + (24.0 if thing.is_solid() else 0.0)
	var near := hero != null and hero.global_position.distance_to(global_position) <= far
	var came := near and not _is_near
	_is_near = near
	match _does:
		"sign":
			# Once each time the player comes near.
			if came:
				Sounds.play(_rules["sound"])
				_dungeon.message.emit(thing.text)
		"stairs":
			if near:
				_dungeon.leave()
		"carry":
			if came:
				_dungeon.carry(self, _room)
		"chest":
			if near and not (_rules["calm"] and _dungeon.is_fight(_room)) and _is_paid(came):
				open()


## Has the player what it needs? came: it is said only once.
func _is_paid(came: bool) -> bool:
	if _rules["needs"] and not _dungeon.keys.has(_rules["needs"]):
		if came:
			_dungeon.happens("needs_key", MadeLists.title(DungeonLists.LOCKS, _rules["needs"]))
		return false
	if thing.price() > Game.coins:
		if came:
			_dungeon.happens("too_dear", thing.price())
		return false
	# Something that costs is bought only by going there on purpose.
	return thing.price() <= 0 or came


## For a portal: the player arrives here, and does not go back at once.
func arrive() -> void:
	_is_near = true
	_rests = maxf(_rules["again"], 0.0)
	_done = _rests > 0.0
	queue_redraw()


func open() -> void:
	_done = true
	_rests = _rules["again"]
	Game.coins -= thing.price()
	if _rules["needs"]:
		_dungeon.use_key(_rules["needs"])
	queue_redraw()
	Sounds.play(_rules["sound"])
	_give()
	if key:
		_dungeon.take_key(key)
		key = ""


func _give() -> void:
	var texts := PackedStringArray()
	var all := ValueList.list()
	for change in thing.gives:
		if change == null:
			continue
		_dungeon.change_value(change)
		texts.append(ValueList.change_text(change, all))
	Game.health = mini(Game.health, int(Gear.value("max_health")))
	if texts:
		_dungeon.message.emit("   ".join(texts))


## Hit by the weapon ("weapon") or by an explosion ("blast").
func break_it(by := "weapon") -> void:
	if _done or not _rules["by"] in [by, "both"]:
		return
	_done = true
	Sounds.play(_rules["sound"])
	_give()
	var dice := randf()
	var first := _chance("leaves")
	if dice < first:
		Pickup.drop(_dungeon, _rules["leaves"], position)
	elif dice < first + _chance("or_leaves"):
		Pickup.drop(_dungeon, _rules["or_leaves"], position)
	if thing.is_solid():
		_dungeon.set_solid(Dungeon.cell_of(position), false)
	if _rules["blast"] > 0.0:
		_dungeon.explode(position, _rules)
	queue_free()


func _chance(what: String) -> float:
	if _rules[what] == "":
		return 0.0
	return float(Gear.value(_rules[what + "_as"])) if _rules[what + "_as"] else _rules[what + "_chance"] / 100.0
