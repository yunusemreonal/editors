@tool
class_name DungeonPainter
## Draws rooms and the things in them. The game and the editor use the same drawing.
## Pictures and colors come from the look of the dungeon (DungeonLook) and from DungeonLists.

const PICTURES := "res://mechanics/dungeon/pictures/"
const ANYTHING := preload(PICTURES + "picture.svg")
const START := preload(PICTURES + "start.svg")


## at: where the top left cell goes. open: the doors that lead somewhere; all others are drawn as wall.
## now: cells that have turned into something else. works: kinds of traps that are up right now. shakes: cells about to give way.
static func draw_room(on: CanvasItem, room: DungeonRoom, at: Vector2, cell: float, open: Array[Vector2i], dungeon: DungeonDef = null, now := {}, works := {}, shakes := {}) -> void:
	var look := DungeonLook.of(dungeon, room)
	var kind_at := func(here: Vector2i) -> String:
		return DungeonRoom.FLOOR if open.has(here) and room.cell(here) == DungeonRoom.WALL else now.get(here, room.cell(here))
	for y in room.rows.size():
		for x in room.rows[y].length():
			var here := Vector2i(x, y)
			var kind: String = kind_at.call(here)
			if kind == DungeonRoom.NOTHING:
				continue
			# A hair larger, so that no lines show between the cells.
			var box := Rect2(at + Vector2(here) * cell, Vector2(cell, cell)).grow(0.25)
			var rules := DungeonLists.cell(kind)
			if shakes.has(here):
				draw_ground(on, box, "pit", look, here, false)
				box.position += Vector2(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04)) * cell
			var below: String = kind_at.call(here + Vector2i.DOWN)
			draw_ground(on, box, rules["looks"], look, here, below != DungeonRoom.NOTHING and DungeonLists.cell(below)["looks"] != "wall")
			draw_cell(on, box, rules, here, works.has(kind))
			# The wall above throws a shadow.
			if rules["looks"] == "floor" and room.cell(here + Vector2i.UP) == DungeonRoom.WALL and not open.has(here + Vector2i.UP) and not open.has(here):
				on.draw_rect(Rect2(box.position, Vector2(box.size.x, cell * look.shadow_high)), look.shadow)


## What lies below the picture of a cell. front: the side of a wall can be seen, because there is floor below it.
static func draw_ground(on: CanvasItem, box: Rect2, looks: String, look: DungeonLook, here: Vector2i, front: bool) -> void:
	match looks:
		"wall":
			draw_wall(on, box, front, look)
		"pit":
			if look.pit:
				on.draw_texture_rect(look.pit, box, false, look.pit_color)
		"floor":
			var picture := look.floor_at(here)
			if picture:
				on.draw_texture_rect(picture, box, false, look.floor_color)


## The picture of the kind itself: spikes, a crack, lava.
static func draw_cell(on: CanvasItem, box: Rect2, rules: Dictionary, here := Vector2i.ZERO, works := false) -> void:
	var picture: Texture2D = rules["picture"]
	if rules["picture_2"] and absi((here.x * 73856093) ^ (here.y * 19349663)) / 8 % 4 == 1:
		picture = rules["picture_2"]
	for each: Texture2D in [picture, rules["picture_up"] if works else null]:
		if each == null:
			continue
		if rules["turned"]:
			on.draw_set_transform(box.get_center(), deg_to_rad(rules["turned"]))
			on.draw_texture_rect(each, Rect2(-box.size / 2.0, box.size), false, rules["color"])
			on.draw_set_transform(Vector2.ZERO)
		else:
			on.draw_texture_rect(each, box, false, rules["color"])


static func draw_wall(on: CanvasItem, box: Rect2, front: bool, look: DungeonLook) -> void:
	var picture := look.wall_front if front else look.wall
	if picture:
		on.draw_texture_rect(picture, box, false, look.wall_color)


## A thing in its cell, as the editor shows it. at: the middle of the cell.
static func draw_thing(on: CanvasItem, room: DungeonRoom, thing: DungeonThing, at: Vector2, cell: float) -> void:
	var color := Color(1, 1, 1, 1.0 if thing.chance >= 1.0 else 0.6)
	if thing.does() == "enemy":
		var enemy := EnemyDef.read(thing.enemy)
		if enemy and enemy.picture:
			draw_figure(on, enemy.picture, at + Vector2(0, cell * 0.36), enemy.tall * cell / DungeonRoom.CELL, color, thing.flipped)
		else:
			on.draw_circle(at, cell * 0.3, Color("#c0483f") * color)
		return
	draw_kind(on, thing, at, cell, room.cell(thing.at) == DungeonRoom.WALL, room.arrow_way(thing.at) if thing.rules()["where"] == "wall" else Vector2i.ZERO, false, color)


## Everything that is no enemy. way: it looks this way out of its wall. done: opened, pressed, open.
static func draw_kind(on: CanvasItem, thing: DungeonThing, at: Vector2, cell: float, on_wall := false, way := Vector2i.ZERO, done := false, color := Color.WHITE) -> void:
	var rules := thing.rules()
	color *= rules["color"] * thing.color
	if thing.does() == "picture" and thing.picture:
		draw_picture(on, thing, at, cell, color)
		return
	if thing.does() in ["switch", "gate", "carry"]:
		color *= DungeonLists.circuit_color(thing.circuit)
	var picture := picture_of(thing.kind, on_wall, done)
	if thing.picture and not done:
		picture = thing.picture
	var side := Vector2(cell, cell) * float(rules["size"])
	if picture.get_width() != picture.get_height():
		# Not every picture is a square.
		side.x *= float(picture.get_width()) / picture.get_height()
	# Large ones still stand on their cell.
	var middle := at if thing.flat or rules["flat"] or on_wall else at + Vector2(0, (cell - side.y) / 2.0)
	var turn := Vector2(way).angle() - PI / 2.0 if way else 0.0
	if turn or thing.flipped:
		on.draw_set_transform(middle, turn, Vector2(-1 if thing.flipped else 1, 1))
		on.draw_texture_rect(picture, Rect2(-side / 2.0, side), false, color)
		on.draw_set_transform(Vector2.ZERO)
	else:
		on.draw_texture_rect(picture, Rect2(middle - side / 2.0, side), false, color)


static func picture_of(kind: String, on_wall := false, done := false) -> Texture2D:
	var rules := DungeonLists.thing(kind)
	if done and rules["picture_done"]:
		return rules["picture_done"]
	if on_wall and rules["picture_wall"]:
		return rules["picture_wall"]
	return rules["picture"] if rules["picture"] else ANYTHING


## A picture of the maker: flat ones fill their cell, the others stand on it.
static func draw_picture(on: CanvasItem, thing: DungeonThing, at: Vector2, cell: float, color := Color.WHITE) -> void:
	var tall := thing.tall * cell
	draw_figure(on, thing.picture, at + Vector2(0, tall / 2.0 if thing.flat else cell * 0.45), tall, color, thing.flipped)


## feet: middle of the lower edge.
static func draw_figure(on: CanvasItem, picture: Texture2D, feet: Vector2, tall: float, color := Color.WHITE, flip := false) -> void:
	var side := picture.get_size() * tall / picture.get_height()
	var box := Rect2(feet - Vector2(side.x / 2.0, side.y), side)
	if flip:
		box.size.x *= -1.0
	on.draw_texture_rect(picture, box, false, color)
