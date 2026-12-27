@tool
extends Control
## The player swinging a weapon again and again, at its real size and speed. The dashed line is how far
## the weapon reached that is worn without the item.

const Hero = preload("res://mechanics/hero/hero.gd")
const HERO := preload("res://mechanics/hero/hero.svg")

var unit := 1.0
## The numbers of the player with and without the item.
var with := {}
var without := {}
var held: Texture2D
## Somebody to hit.
var foe: EnemyDef

var _hero: HeroBrain
var _hit := 0.0


func _init() -> void:
	clip_contents = true


func start() -> void:
	_hero = HeroBrain.new(func(key: String) -> Variant: return with.get(key, HeroBrain.USUAL.get(key, 1)))
	_hero.facing = Vector2.RIGHT
	queue_redraw()


func _process(delta: float) -> void:
	if _hero == null or not is_visible_in_tree():
		return
	_hero.step(delta, Vector2.ZERO)
	_hero.swing(Vector2.RIGHT)
	_hit = maxf(_hit - delta, 0.0)
	if foe and _hero.struck.is_empty() and _hero.sword_touches(_foe_at(), foe.body):
		_hero.struck.append(foe)
		_hit = 0.1
	queue_redraw()


## Just where the shorter of the two still hits.
func _foe_at() -> Vector2:
	return Vector2(float(with.get("sword_reach", 60.0)) + foe.body - 4.0, 0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#17131f"))
	if _hero == null:
		return
	var reach := maxf(with.get("sword_reach", 60.0), without.get("sword_reach", 60.0))
	var zoom := minf(size.y / (reach * 2.0 + 24.0), size.x / (reach * 1.5 + 110.0))
	var middle := Vector2(minf(reach * 0.5 + 30.0, 80.0) * zoom, size.y / 2.0)
	# Ground, one line per cell of the dungeon.
	for i in ceili(size.x / (DungeonRoom.CELL * zoom)) + 1:
		draw_line(Vector2(i * DungeonRoom.CELL * zoom, 0), Vector2(i * DungeonRoom.CELL * zoom, size.y), Color(1, 1, 1, 0.05))
	_draw_reach(middle, zoom, without, Color(1, 1, 1, 0.55), true)
	_draw_reach(middle, zoom, with, Color("#7fc4f0"), false)
	if foe and foe.picture:
		var at := middle + _foe_at() * zoom
		DungeonPainter.draw_figure(self, foe.picture, at + Vector2(0, foe.body * 0.8 * zoom), foe.tall * zoom, Color(3, 3, 3) if _hit > 0.0 else Color.WHITE)
	DungeonPainter.draw_figure(self, HERO, middle + Vector2(0, 11 * zoom), 56.0 * zoom)
	Hero.draw_sword_on(self, _hero, middle, zoom, held if held else Hero.SWORD)


func _draw_reach(middle: Vector2, zoom: float, numbers: Dictionary, color: Color, dashed: bool) -> void:
	var reach: float = float(numbers.get("sword_reach", 0.0)) * zoom
	var half := deg_to_rad(minf(numbers.get("sword_angle", 0.0), 360.0)) / 2.0
	var points := PackedVector2Array([middle])
	for i in 33:
		points.append(middle + Vector2.from_angle(lerpf(-half, half, i / 32.0)) * reach)
	points.append(middle)
	if dashed:
		for i in points.size() - 1:
			draw_dashed_line(points[i], points[i + 1], color, 1.5 * unit, 5.0 * unit)
	else:
		draw_colored_polygon(points, Color(color, 0.1))
		draw_polyline(points, color, 2.0 * unit, true)
