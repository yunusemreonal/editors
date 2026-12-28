@tool
extends Control
## Shows one round of a battle: how far apart the units are, how many are left and how healthy they are.
## The attacker comes from the left, the defender stands on the right. Every kind of unit has a line of its own.

const Source = preload("unit_source.gd")
const COLORS := [Color("#d9803f"), Color("#5f9ad1")]

var units := {}
var unit := 1.0
## What Battle.fight told: [{round, sides: [[{key, count, at, health, away}], [...]]}]
var story: Array = []
var at_round := 0:
	set(value):
		at_round = clampi(value, 0, maxi(story.size() - 1, 0))
		queue_redraw()

var _low := 0.0
var _high := 1.0


func show_story(told: Array) -> void:
	story = told
	_low = INF
	_high = -INF
	for round_told: Dictionary in story:
		for side: Array in round_told["sides"]:
			for stack: Dictionary in side:
				_low = minf(_low, stack["at"])
				_high = maxf(_high, stack["at"])
	if _low == INF:
		_low = 0.0
		_high = 0.0
	var lines: int = story[0]["sides"][0].size() + story[0]["sides"][1].size() if story else 0
	custom_minimum_size.y = (lines * 34 + 26) * unit
	at_round = 0


func _place(at: float) -> float:
	var edge := 95.0 * unit
	return size.x * 0.5 if is_equal_approx(_low, _high) else lerpf(edge, size.x - edge, (at - _low) / (_high - _low))


func _draw() -> void:
	if story.is_empty():
		return
	var font := get_theme_default_font()
	var letters := roundi(12 * unit)
	var line := 0
	var floor_y := size.y - 20 * unit
	draw_line(Vector2(0, floor_y), Vector2(size.x, floor_y), Color(1, 1, 1, 0.25))
	for side in 2:
		for stack: Dictionary in story[at_round]["sides"][side]:
			var x := _place(stack["at"])
			var y := line * 34.0 * unit
			var alive: bool = stack["health"] > 0.0 and not stack["away"]
			var see := 1.0 if alive else 0.35
			var box := Rect2(x - 62 * unit if side == 0 else x + 2 * unit, y + 2 * unit, 60 * unit, 30 * unit)
			draw_rect(box, Color(COLORS[side], 0.22 * see))
			draw_line(Vector2(x, y), Vector2(x, y + 34 * unit), Color(COLORS[side], see), 2 * unit)
			var def: UnitDef = units.get(stack["key"])
			if def and def.icon:
				draw_texture_rect(def.icon, Rect2(box.position + Vector2(3, 2) * unit, Vector2(22, 22) * unit), false, Color(1, 1, 1, see))
			var words := "ran off" if stack["away"] else "×%d" % stack["count"]
			draw_string(font, box.position + Vector2(27, 17) * unit, words, HORIZONTAL_ALIGNMENT_LEFT, 32 * unit, letters if not stack["away"] else roundi(9 * unit), Color(1, 1, 1, see))
			var bar := Rect2(box.position + Vector2(2, 25) * unit, Vector2(56, 3) * unit)
			draw_rect(bar, Color(0, 0, 0, 0.5))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * stack["health"], bar.size.y)), Color("#8fae5d").lerp(Color("#c4473a"), 1.0 - stack["health"]))
			line += 1
	draw_string(font, Vector2(4, size.y - 5) * Vector2(unit, 1), "%s km" % Source.short(_high - _low), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(11 * unit), Color(1, 1, 1, 0.6))
