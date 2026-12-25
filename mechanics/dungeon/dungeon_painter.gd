@tool
class_name DungeonPainter
## Draws rooms and the things in them. The game and the editor use the same drawing.

const PICTURES := "res://mechanics/dungeon/pictures/"
const FLOORS: Array[Texture2D] = [preload(PICTURES + "floor_1.svg"), preload(PICTURES + "floor_2.svg"), preload(PICTURES + "floor_3.svg")]
const WALL := preload(PICTURES + "wall.svg")
const WALL_FRONT := preload(PICTURES + "wall_front.svg")
const PIT := preload(PICTURES + "pit.svg")
const SPIKES_DOWN := preload(PICTURES + "spikes_down.svg")
const SPIKES_UP := preload(PICTURES + "spikes_up.svg")
const CHEST := preload(PICTURES + "chest.svg")
const POT := preload(PICTURES + "pot.svg")
const TORCH := preload(PICTURES + "torch.svg")
const BRAZIER := preload(PICTURES + "brazier.svg")
const STAIRS := preload(PICTURES + "stairs.svg")
const START := preload(PICTURES + "start.svg")
const KEY := preload(PICTURES + "key.svg")
const CRACK := preload(PICTURES + "crack.svg")
const SWITCH := preload(PICTURES + "switch.svg")
const SWITCH_DOWN := preload(PICTURES + "switch_down.svg")
const GATE := preload(PICTURES + "gate.svg")
const ARROWS := preload(PICTURES + "arrows.svg")
const SIGN := preload(PICTURES + "sign.svg")
const ANYTHING := preload(PICTURES + "picture.svg")


## at: where the top left cell goes. open: the doors that lead somewhere; all others are drawn as wall.
## broken: cracked walls that are gone.
static func draw_room(on: CanvasItem, room: DungeonRoom, at: Vector2, cell: float, open: Array[Vector2i], look: DungeonDef = null, broken := {}) -> void:
	var floor_color := look.floor_color if look else Color.WHITE
	for y in room.rows.size():
		for x in room.rows[y].length():
			var here := Vector2i(x, y)
			# A hair larger, so that no lines show between the cells.
			var box := Rect2(at + Vector2(here) * cell, Vector2(cell, cell)).grow(0.25)
			var kind := room.cell(here)
			if kind == DungeonRoom.WALL and open.has(here):
				kind = DungeonRoom.FLOOR
			elif kind == DungeonRoom.CRACKED and broken.has(here):
				kind = DungeonRoom.FLOOR
			match kind:
				DungeonRoom.WALL, DungeonRoom.CRACKED:
					var under := here + Vector2i.DOWN
					var front := open.has(under) or broken.has(under) or not room.cell(under) in [DungeonRoom.WALL, DungeonRoom.CRACKED, DungeonRoom.NOTHING]
					draw_wall(on, box, front, look)
					if kind == DungeonRoom.CRACKED:
						on.draw_texture_rect(CRACK, box, false)
				DungeonRoom.PIT:
					on.draw_texture_rect(look.pit_picture if look and look.pit_picture else PIT, box, false, floor_color)
				DungeonRoom.FLOOR, DungeonRoom.SPIKES:
					on.draw_texture_rect(look.floor_picture if look and look.floor_picture else _floor(here), box, false, floor_color)
					if kind == DungeonRoom.SPIKES:
						on.draw_texture_rect(SPIKES_DOWN, box, false)
					# The wall above throws a shadow.
					if room.cell(here + Vector2i.UP) == DungeonRoom.WALL and not open.has(here + Vector2i.UP) and not open.has(here):
						on.draw_rect(Rect2(box.position, Vector2(box.size.x, cell * 0.22)), Color(0, 0, 0, 0.28))


## front: the side of the wall can be seen, because there is floor below it.
static func draw_wall(on: CanvasItem, box: Rect2, front: bool, look: DungeonDef = null) -> void:
	var own := (look.wall_front_picture if front else look.wall_picture) if look else null
	var usual := WALL_FRONT if front else WALL
	on.draw_texture_rect(own if own else usual, box, false, look.wall_color if look else Color.WHITE)


## Mostly the plain one, here and there another.
static func _floor(at: Vector2i) -> Texture2D:
	var number := absi((at.x * 73856093) ^ (at.y * 19349663)) / 8 % 9
	return FLOORS[number if number < FLOORS.size() else 0]


## A thing in its cell. at: the middle of the cell.
static func draw_thing(on: CanvasItem, room: DungeonRoom, thing: DungeonThing, at: Vector2, cell: float) -> void:
	var color := Color(1, 1, 1, 1.0 if thing.chance >= 1.0 else 0.6)
	if thing.kind == DungeonThing.Kind.ENEMY:
		var enemy := EnemyDef.read(thing.enemy)
		if enemy and enemy.picture:
			draw_figure(on, enemy.picture, at + Vector2(0, cell * 0.36), enemy.tall * cell / DungeonRoom.CELL, color)
		else:
			on.draw_circle(at, cell * 0.3, Color("#c0483f") * color)
		return
	var box := Rect2(at - Vector2(cell, cell) / 2.0, Vector2(cell, cell))
	match thing.kind:
		DungeonThing.Kind.PICTURE:
			if thing.picture:
				draw_picture(on, thing, at, cell, color)
			else:
				on.draw_texture_rect(ANYTHING, box, false, color)
			return
		DungeonThing.Kind.SWITCH:
			on.draw_texture_rect(SWITCH, box, false, DungeonThing.CIRCUIT_COLORS[thing.circuit] * color)
			return
		DungeonThing.Kind.GATE:
			on.draw_texture_rect(GATE, box, false, DungeonThing.CIRCUIT_COLORS[thing.circuit] * color)
			return
		DungeonThing.Kind.ARROWS:
			draw_arrows(on, at, cell, room.arrow_way(thing.at), color)
			return
	var picture := picture_of(thing.kind, room.cell(thing.at) == DungeonRoom.WALL)
	on.draw_texture_rect(picture, Rect2(at - Vector2(cell, cell) / 2.0, Vector2(cell, cell)), false, color)


static func picture_of(kind: DungeonThing.Kind, on_wall := false) -> Texture2D:
	match kind:
		DungeonThing.Kind.CHEST:
			return CHEST
		DungeonThing.Kind.POT:
			return POT
		DungeonThing.Kind.TORCH:
			return TORCH if on_wall else BRAZIER
		DungeonThing.Kind.STAIRS:
			return STAIRS
		DungeonThing.Kind.SWITCH:
			return SWITCH
		DungeonThing.Kind.GATE:
			return GATE
		DungeonThing.Kind.ARROWS:
			return ARROWS
		DungeonThing.Kind.SIGN:
			return SIGN
		DungeonThing.Kind.PICTURE:
			return ANYTHING
	return START


## A picture of the maker: flat ones fill their cell, the others stand on it.
static func draw_picture(on: CanvasItem, thing: DungeonThing, at: Vector2, cell: float, color := Color.WHITE) -> void:
	var tall := thing.tall * cell
	draw_figure(on, thing.picture, at + Vector2(0, tall / 2.0 if thing.flat else cell * 0.45), tall, color)


## The hole looks into the room.
static func draw_arrows(on: CanvasItem, at: Vector2, cell: float, way: Vector2i, color := Color.WHITE) -> void:
	on.draw_set_transform(at, Vector2(way).angle() - PI / 2.0)
	on.draw_texture_rect(ARROWS, Rect2(-Vector2(cell, cell) / 2.0, Vector2(cell, cell)), false, color)
	on.draw_set_transform(Vector2.ZERO)


## feet: middle of the lower edge.
static func draw_figure(on: CanvasItem, picture: Texture2D, feet: Vector2, tall: float, color := Color.WHITE, flip := false) -> void:
	var side := picture.get_size() * tall / picture.get_height()
	var box := Rect2(feet - Vector2(side.x / 2.0, side.y), side)
	if flip:
		box.size.x *= -1.0
	on.draw_texture_rect(picture, box, false, color)
