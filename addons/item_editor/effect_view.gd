@tool
extends Control
## The player and an enemy get an effect, again and again, with the rules of the game.

const HERO := preload("res://mechanics/hero/hero.svg")

var unit := 1.0
var effect: EffectDef
var foe: EnemyDef
var numbers := {}
## Given this many times, one shortly after the other.
var times := 1

var _fight: Fight
var _other: EnemyBrain
var _given := 0
var _next := 0.0
var _over := 0.0


func _init() -> void:
	clip_contents = true


func start() -> void:
	_fight = null
	queue_redraw()
	if effect == null:
		return
	_fight = Fight.new()
	_fight.colors = numbers.get("damage_kinds", {})
	var hero := HeroBrain.new(func(key: String) -> Variant: return numbers.get(key, HeroBrain.USUAL.get(key, 1)))
	hero.health = int(numbers.get("max_health", 6))
	if effect.damage < 0:
		hero.health = 1
	hero.at = Vector2(-70, 0)
	hero.facing = Vector2.RIGHT
	_fight.set_hero(hero)
	_other = EnemyBrain.new(foe if foe else EnemyDef.new(), Vector2(70, 0))
	_fight.join(_other)
	_given = 0
	_next = 0.4
	_over = 0.0


func _process(delta: float) -> void:
	if _fight == null or not is_visible_in_tree():
		return
	delta = minf(delta, 0.05)
	_next -= delta
	if _given < times and _next <= 0.0:
		_given += 1
		_next = 0.5
		_fight.give(_fight.hero, effect.id())
		_fight.give(_other, effect.id())
	# Both would like to walk around.
	var way := Vector2(sin(Time.get_ticks_msec() / 350.0), 0)
	_fight.hero.step(delta, way)
	_fight.hero.at.x = clampf(_fight.hero.at.x + _fight.hero.velocity.x * delta, -110.0, -36.0)
	if not _other.effects.is_stopped() and _other.health > 0:
		_other.at.x = clampf(_other.at.x + way.x * _other.def.speed * _other.effects.walk() * delta, 36.0, 110.0)
	_fight.step(delta)
	if _given >= times and _fight.hero.effects.active.is_empty() and _other.effects.active.is_empty():
		_over += delta
		if _over > 1.2:
			start()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#17131f"))
	if _fight == null:
		return
	var big := minf(size.y / 165.0, size.x / 300.0)
	var middle := size / 2.0 + Vector2(0, 42 * big)
	var to_view := func(at: Vector2) -> Vector2: return middle + at * big
	var hero := _fight.hero
	draw_line(Vector2(0, middle.y + 16 * big), Vector2(size.x, middle.y + 16 * big), Color(1, 1, 1, 0.1), 1.0)
	DungeonPainter.draw_figure(self, HERO, to_view.call(hero.at + Vector2(0, 16)), (14.0 if hero.health <= 0 else 40.0) * big, FightPainter.tint(hero.effects), hero.velocity.x < 0.0)
	FightPainter.effects(self, hero.effects, to_view.call(hero.at + Vector2(0, 16)), 14.0 * big, 40.0 * big, big)
	var picture := _other.def.picture
	if picture:
		DungeonPainter.draw_figure(self, picture, to_view.call(_other.at + Vector2(0, 16)), _other.def.tall * big * (0.3 if _other.health <= 0 else 1.0), FightPainter.tint(_other.effects))
	FightPainter.effects(self, _other.effects, to_view.call(_other.at + Vector2(0, 16)), _other.def.body * big, _other.def.tall * big, big)
	_bar(to_view.call(hero.at + Vector2(0, 24)), 46 * big, hero.health / maxf(numbers.get("max_health", 6), 1.0), Color("#6fbf5e"), big)
	_bar(to_view.call(_other.at + Vector2(0, 24)), 46 * big, float(_other.health) / _other.def.health, Color("#e0564b"), big)
	FightPainter.sights(self, _fight, to_view, big, get_theme_default_font())


func _bar(at: Vector2, wide: float, part: float, color: Color, big: float) -> void:
	var box := Rect2(at.x - wide / 2.0, at.y, wide, 5 * big)
	draw_rect(box.grow(1.5), Color("#2b2130"))
	draw_rect(Rect2(box.position, Vector2(wide * clampf(part, 0.0, 1.0), box.size.y)), color)
