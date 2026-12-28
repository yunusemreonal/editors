@tool
extends Control
## Where an enemy stands among all others: one line for each number, a dot for each enemy, this one is large.

const Recipes = preload("res://addons/battle_rows/enemy_recipes.gd")
const ROWS := {"health": "Health", "damage": "Damage", "speed": "Speed", "coins": "Coins"}

var def: EnemyDef
var unit := 1.0


func show_def(to: EnemyDef) -> void:
	def = to
	custom_minimum_size.y = ROWS.size() * 24.0 * unit
	queue_redraw()


func _draw() -> void:
	if def == null:
		return
	var font := get_theme_default_font()
	var letters := roundi(get_theme_default_font_size() * 0.9)
	var all := EnemyDef.all().values()
	var left := 62.0 * unit
	var right := size.x - 44.0 * unit
	var at := 0
	for key: String in ROWS:
		var y := (at + 0.5) * 24.0 * unit
		at += 1
		draw_string(font, Vector2(0, y + letters * 0.35), ROWS[key], HORIZONTAL_ALIGNMENT_LEFT, left, letters, Color(1, 1, 1, 0.7))
		var most := 1.0
		for other: EnemyDef in all:
			most = maxf(most, Recipes.number_of(other, key))
		most = maxf(most, Recipes.number_of(def, key))
		draw_line(Vector2(left, y), Vector2(right, y), Color(1, 1, 1, 0.12), 2 * unit)
		# One boss with a lot of health would press all others together; the root gives them room.
		var x_of := func(value: float) -> float: return lerpf(left, right, sqrt(maxf(value, 0.0) / most))
		for other: EnemyDef in all:
			if other != def:
				draw_circle(Vector2(x_of.call(Recipes.number_of(other, key)), y), 3.5 * unit, Color(1, 1, 1, 0.4))
		var mine := Recipes.number_of(def, key)
		draw_circle(Vector2(x_of.call(mine), y), 7.5 * unit, Color("#2b2130"))
		draw_circle(Vector2(x_of.call(mine), y), 6.0 * unit, Color("#f2d27a"))
		draw_string(font, Vector2(right + 10 * unit, y + letters * 0.35), String.num(mine, 1).trim_suffix(".0"), HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


func _get_tooltip(at: Vector2) -> String:
	var row := int(at.y / (24.0 * unit))
	if def == null or row < 0 or row >= ROWS.size():
		return ""
	var key: String = ROWS.keys()[row]
	var all := EnemyDef.all().values()
	all.sort_custom(func(a: EnemyDef, b: EnemyDef) -> bool: return Recipes.number_of(a, key) < Recipes.number_of(b, key))
	return "\n".join(PackedStringArray(all.map(func(foe: EnemyDef) -> String: return "%s: %s%s" % [foe.name, String.num(Recipes.number_of(foe, key), 1).trim_suffix(".0"), "  ◀" if foe == def else ""])))
