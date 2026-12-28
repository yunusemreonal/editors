@tool
extends Control
## Shows an attack from above, again and again, together with the player. The white dots can be dragged:
## how far, how wide, and from which distance it starts.

signal move_started
signal shape_changed(key: String, to: float)
signal move_ended

const HERO := preload("res://mechanics/hero/hero.svg")
const BLUE := Color("#7fc4f0")

var def: EnemyDef
var attack: EnemyAttack
var now := 0.0
var unit := 1.0

var _dragged := ""
var _over := ""
var _zoom := 1.0


func _init() -> void:
	clip_contents = true


## Does it go in all directions? Otherwise the enemy stands on the left, where the attack has more room.
func _is_around() -> bool:
	return attack == null or attack.does() in [EnemyAttack.Kind.CIRCLE, EnemyAttack.Kind.SUMMON, EnemyAttack.Kind.HEAL] or (attack.does() == EnemyAttack.Kind.SHOT and attack.shots > 1 and attack.angle > 200.0)


func _middle() -> Vector2:
	return size * 0.5 if _is_around() else Vector2(minf(size.x * 0.5, size.y * 0.55), size.y * 0.5)


## Size of a pixel of the game.
func zoom() -> float:
	if _dragged or attack == null:
		return _zoom
	var far := maxf(attack.to_distance, def.high())
	# How much has to be seen above and below.
	var high := def.high()
	match attack.does():
		EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE, EnemyAttack.Kind.JUMP, EnemyAttack.Kind.HEAL, EnemyAttack.Kind.BLINK:
			high = maxf(high, attack.reach + 8.0)
		EnemyAttack.Kind.GROUND:
			high = maxf(high, attack.mark_spread + attack.mark_size)
		EnemyAttack.Kind.SUMMON:
			high = def.body + 90.0
		EnemyAttack.Kind.SHOT:
			high = maxf(high, 170.0 if _is_around() else 90.0)
	match attack.does():
		EnemyAttack.Kind.GROUND:
			far = minf(far, 260.0) + attack.mark_spread
		EnemyAttack.Kind.SUMMON:
			far = minf(far, 220.0)
		EnemyAttack.Kind.HEAL:
			far = maxf(minf(far, 220.0), attack.reach)
		EnemyAttack.Kind.SHOT:
			# Shots go far; what happens near the enemy matters more.
			far = minf(far, maxf(340.0, def.high()))
		EnemyAttack.Kind.JUMP, EnemyAttack.Kind.BLINK:
			far += attack.reach
		_:
			far = maxf(far, attack.farthest(def.body) + def.body)
	_zoom = clampf(minf((size.x - _middle().x) * 0.94 / maxf(far, 30.0), size.y * 0.47 / maxf(high, 30.0)), 0.1, 3.0 * unit)
	return _zoom


## On a circle this far around the enemy, as low as it can still be seen.
func _on_circle(far: float) -> Vector2:
	var pixels := far * zoom()
	var turn := asin(clampf((size.y * 0.5 - 12.0 * unit) / maxf(pixels, 1.0), 0.0, 1.0))
	return _middle() + Vector2.from_angle(turn) * pixels


## Name -> where it is.
func handles() -> Dictionary[String, Vector2]:
	var result: Dictionary[String, Vector2] = {}
	if attack == null:
		return result
	var middle := _middle()
	result["to_distance"] = _on_circle(attack.to_distance)
	if attack.from_distance > 0.0:
		result["from_distance"] = _on_circle(attack.from_distance)
	match attack.does():
		EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE, EnemyAttack.Kind.DASH, EnemyAttack.Kind.BEAM, EnemyAttack.Kind.HEAL:
			result["reach"] = middle + Vector2(attack.reach, 0) * zoom()
		EnemyAttack.Kind.BLINK:
			result["reach"] = _player_at() + Vector2(attack.reach, 0) * zoom()
		EnemyAttack.Kind.JUMP:
			result["reach"] = _player_at() + Vector2(0, -attack.reach) * zoom()
		EnemyAttack.Kind.GROUND:
			result["mark_size"] = _player_at() + Vector2(0, -attack.mark_size) * zoom()
			if attack.shots > 1:
				result["mark_spread"] = _player_at() + Vector2(0, -attack.mark_spread) * zoom()
		EnemyAttack.Kind.SHOT:
			if attack.blast > 0.0:
				result["blast"] = _player_at() + Vector2(0, -attack.blast) * zoom()
	if attack.does() == EnemyAttack.Kind.SWING:
		result["angle"] = middle + Vector2.from_angle(-deg_to_rad(attack.angle) / 2.0) * attack.reach * zoom()
	elif attack.does() == EnemyAttack.Kind.SHOT and attack.shots > 1 and attack.angle < 360.0:
		result["angle"] = middle + Vector2.from_angle(-deg_to_rad(attack.angle) / 2.0) * 90.0 * zoom()
	return result


## Where the player stands in the picture.
func _player_at() -> Vector2:
	var far := minf(attack.to_distance * 0.86, 300.0)
	if attack.does() in [EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE, EnemyAttack.Kind.DASH, EnemyAttack.Kind.BEAM]:
		far = minf(attack.to_distance, attack.farthest(def.body) + 6.0) * 0.86
	elif attack.does() == EnemyAttack.Kind.GROUND or attack.does() in [EnemyAttack.Kind.JUMP, EnemyAttack.Kind.BLINK, EnemyAttack.Kind.HEAL]:
		far = minf(attack.to_distance * 0.86, 260.0)
	return _middle() + Vector2(far, 0) * zoom()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3d3849"))
	if attack == null or def == null:
		return
	var big := zoom()
	var middle := _middle()
	var cell := DungeonRoom.CELL * big
	for i in range(-12, 13):
		draw_line(Vector2(middle.x + i * cell, 0), Vector2(middle.x + i * cell, size.y), Color(1, 1, 1, 0.05))
		draw_line(Vector2(0, middle.y + i * cell), Vector2(size.x, middle.y + i * cell), Color(1, 1, 1, 0.05))
	# The attack starts when the player is between these two circles.
	draw_arc(middle, attack.to_distance * big, 0, TAU, 72, Color(BLUE, 0.7), 1.5 * unit, true)
	if attack.from_distance > 0.0:
		draw_arc(middle, attack.from_distance * big, 0, TAU, 72, Color(BLUE, 0.45), 1.5 * unit, true)
	var hit_from := attack.ready_time
	var hit_to := hit_from + attack.hit_length()
	var hits := now >= hit_from and now < hit_to
	var ready := clampf(now / maxf(attack.ready_time, 0.01), 0.0, 1.0) if now < hit_from else 0.0
	var at := middle
	if attack.does() == EnemyAttack.Kind.DASH:
		at += Vector2(attack.reach * clampf((now - hit_from) / maxf(attack.hit_time, 0.01), 0.0, 1.0), 0) * big
	var up := 0.0
	if attack.does() == EnemyAttack.Kind.JUMP:
		var part := clampf((now - hit_from) / maxf(attack.hit_time, 0.01), 0.0, 1.0)
		at = middle.lerp(_player_at(), part)
		up = sin(part * PI) * MadeLists.value(EnemyLists.ATTACKS, attack.kind, "high") * big
		FightPainter.place(self, _player_at(), attack.reach * big, part if now >= hit_from else 0.0, attack.warning_color())
	elif attack.does() == EnemyAttack.Kind.BLINK:
		if now >= hit_from:
			at = _player_at() + Vector2(attack.reach, 0) * big
			var part := clampf((now - hit_from) / 0.3, 0.0, 1.0)
			for place: Vector2 in [middle, at]:
				draw_arc(place, def.body * 2.0 * part * big, 0, TAU, 40, Color(attack.warning_color(), 1.0 - part), 3.0 * unit, true)
	elif attack.does() == EnemyAttack.Kind.HEAL and hits:
		draw_circle(middle, attack.reach * big, Color(attack.warning_color(), 0.3))
	elif attack.does() == EnemyAttack.Kind.GROUND:
		_draw_places(big)
	elif attack.does() == EnemyAttack.Kind.SUMMON:
		_draw_called(big)
	# A beam that turns begins beside the player here, to show how far it gets.
	var way := Vector2.RIGHT
	if attack.does() == EnemyAttack.Kind.BEAM and attack.burst_turn:
		var sweep := deg_to_rad(absf(attack.burst_turn)) * attack.hit_time
		way = way.rotated(sweep * (clampf((now - hit_from) / maxf(attack.hit_time, 0.01), 0.0, 1.0) - 1.0))
	if now < hit_to:
		AttackPainter.draw(self, attack, at, way, def.body, ready, hits, big)
	else:
		AttackPainter.draw(self, attack, middle, Vector2.RIGHT, def.body, 0.0, false, big)
	DungeonPainter.draw_figure(self, HERO, _player_at() + Vector2(0, 14) * big, 32.0 * big, Color(1, 1, 1, 0.85), true)
	var picture := def.picture
	if now < hit_from and attack.ready_picture:
		picture = attack.ready_picture
	elif hits and attack.hit_picture:
		picture = attack.hit_picture
	if picture:
		DungeonPainter.draw_figure(self, picture, at + Vector2(0, def.body * 0.8 * big - up), def.high() * big, (Color(1.6, 1.6, 1.6) if hits else Color.WHITE) * def.tint)
	draw_arc(at, def.body * big, 0, TAU, 32, Color(1, 1, 1, 0.4), 1.0 * unit, true)
	if def.shield > 0.0:
		# It is down while it hits and rests.
		var half := deg_to_rad(minf(def.shield, 359.0)) / 2.0
		draw_arc(at, (def.body + 7.0) * big, -half, half, 32, Color(0.75, 0.85, 1.0, 0.9 if now < hit_from else 0.15), 3.5 * big, true)
	if attack.does() == EnemyAttack.Kind.SHOT:
		_draw_shots(big)
	var dots := handles()
	for key in dots:
		var wide := (7.0 if key == _over or key == _dragged else 5.0) * unit
		draw_circle(dots[key], wide + 1.5 * unit, Color("#2b2130"))
		draw_circle(dots[key], wide, BLUE if key.ends_with("distance") else Color.WHITE)
	_tell(dots)


## Every shot flies as it does in the game: one after the other, turning to the player.
func _draw_shots(big: float) -> void:
	var player := (_player_at() - _middle()) / big
	var color: Color = BattleLists.color_of(attack.damage_kind)
	for burst in attack.bursts:
		var gone := now - attack.ready_time - burst * attack.burst_gap
		if gone < 0.0:
			break
		for way in attack.shot_ways(Vector2.RIGHT.rotated(deg_to_rad(burst * attack.burst_turn))):
			var at := way * def.body
			var far := gone * attack.shot_speed
			if attack.homing > 0.0:
				var steps := mini(ceili(gone * 30.0), 120)
				var turn := deg_to_rad(attack.homing) * gone / maxf(steps, 1)
				for i in steps:
					way = way.rotated(clampf(way.angle_to(player - at), -turn, turn))
					at += way * far / steps
			else:
				at += way * far
			if far < attack.reach:
				FightPainter.shot_of(self, attack.shot_picture, attack.shot_size, color, _middle() + at * big, way, big)
			elif attack.blast > 0.0 and gone - attack.reach / attack.shot_speed < 0.3:
				draw_arc(_middle() + at.limit_length(attack.reach) * big, attack.blast * big, 0, TAU, 32, color, 3.0 * unit, true)
	if attack.blast > 0.0:
		draw_arc(_player_at(), attack.blast * big, 0, TAU, 40, Color(color, 0.4), 1.5 * unit, true)


## The places always lie the same here; in the game they are thrown like dice.
func _draw_places(big: float) -> void:
	var color: Color = BattleLists.color_of(attack.damage_kind) if attack.damage_kind else attack.warning_color()
	var since := now - attack.ready_time
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	draw_arc(_player_at(), attack.mark_spread * big, 0, TAU, 60, Color(1, 1, 1, 0.15), 1.0 * unit, true)
	for i in attack.shots:
		var off := Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * attack.mark_spread if i else Vector2.ZERO
		if since < 0.0:
			draw_arc(_player_at() + off * big, attack.mark_size * big, 0, TAU, 32, Color(color, 0.25), 1.0 * unit, true)
		elif since < attack.mark_time:
			FightPainter.place(self, _player_at() + off * big, attack.mark_size * big, since / maxf(attack.mark_time, 0.01), color)
		elif since < attack.mark_time + maxf(attack.mark_stays, 0.2):
			FightPainter.place(self, _player_at() + off * big, attack.mark_size * big, 1.0, color, true)


func _draw_called(big: float) -> void:
	var called := EnemyDef.read(attack.enemy)
	if called == null or called.picture == null:
		return
	var there := now >= attack.ready_time
	for i in attack.shots:
		var at := _middle() + Vector2.from_angle(-PI / 2.0 + TAU * (i + 0.5) / attack.shots) * (def.body + called.body + 24.0) * big
		DungeonPainter.draw_figure(self, called.picture, at + Vector2(0, called.body * 0.8 * big), called.high() * big, Color(1, 1, 1, 1.0 if there else 0.25))


## What the dot under the mouse means.
func _tell(dots: Dictionary[String, Vector2]) -> void:
	var told := _dragged if _dragged else _over
	if told and dots.has(told):
		var words: String = {"reach": "Reaches %d", "angle": "%d degrees wide", "to_distance": "Starts closer than %d", "from_distance": "Starts farther than %d", "mark_size": "Each place reaches %d", "mark_spread": "Up to %d away from the player", "blast": "Explodes, %d px"}[told] % roundi(attack.get(told))
		var font := get_theme_default_font()
		var letters := get_theme_default_font_size()
		var place := dots[told] + Vector2(12, -8) * unit
		place.x = minf(place.x, size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x - 4)
		draw_string_outline(font, place, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(6 * unit), Color("#2b2130"))
		draw_string(font, place, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


func _handle_at(at: Vector2) -> String:
	var dots := handles()
	var best := 12.0 * unit
	var found := ""
	for key in dots:
		if dots[key].distance_to(at) < best:
			best = dots[key].distance_to(at)
			found = key
	return found


func _gui_input(event: InputEvent) -> void:
	if attack == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_dragged = _handle_at(event.position)
			if _dragged:
				move_started.emit()
		elif _dragged:
			_dragged = ""
			move_ended.emit()
	elif event is InputEventMouseMotion:
		if _dragged:
			var way: Vector2 = event.position - _middle()
			if _dragged in ["mark_size", "mark_spread", "blast"] or (_dragged == "reach" and attack.does() in [EnemyAttack.Kind.JUMP, EnemyAttack.Kind.BLINK]):
				way = event.position - _player_at()
			if _dragged == "angle":
				shape_changed.emit("angle", clampf(snappedf(rad_to_deg(absf(way.angle())) * 2.0, 5.0), 5.0, 355.0))
			else:
				shape_changed.emit(_dragged, clampf(snappedf(way.length() / zoom(), 5.0), 0.0 if _dragged == "from_distance" else 10.0, 2000.0))
		else:
			_over = _handle_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over or _dragged else Control.CURSOR_ARROW
	queue_redraw()
