@tool
extends Control
## The player striking again and again, with the rules, the size and the speed of the game. The dashed line is
## how far the weapon reaches that is worn without the item. The white dots of a move can be dragged.

signal move_started
signal shape_changed(key: String, to: float)
signal move_ended

const HERO := preload("res://mechanics/hero/hero.svg")
const BLUE := Color("#7fc4f0")
## Shots go far; here they are shown up to this distance.
const FAR := 330.0

var unit := 1.0
## The numbers of the player with and without the item; "kit" is what is worn.
var with := {}
var without := {}
## Who stands there to be hit.
var foe: EnemyDef
## Only this move, again and again, with dots to drag. null: all of them, one after the other.
var only: WeaponMove
var is_charged := false
## Are there dots to drag?
var can_change := true
var speed := 1.0

var _fight: Fight
var _hero: HeroBrain
var _wait := 0.0
var _dragged := ""
var _over := ""
var _zoom := 1.0


func _init() -> void:
	clip_contents = true


func start() -> void:
	var kit := with.get("kit") as GearKit
	if kit and only:
		var one := GearKit.new()
		one.damage_kind = kit.damage_kind
		one.held = kit.held
		one.powers = kit.powers
		one.combo_time = 0.0
		if is_charged:
			one.charged = only
			one.charge_time = kit.charge_time
		else:
			one.moves = [only]
		kit = one
	var numbers := with.duplicate()
	numbers["kit"] = kit
	_hero = HeroBrain.new(func(key: String) -> Variant: return numbers.get(key, HeroBrain.USUAL.get(key, 1)))
	_hero.facing = Vector2.RIGHT
	_fight = Fight.new()
	_fight.colors = with.get("damage_kinds", {})
	_fight.set_hero(_hero)
	_fight.is_blocked = _is_outside
	_put_foes()
	_wait = 0.3
	queue_redraw()


## One right in front, two behind it, for what goes on to others.
func _put_foes() -> void:
	if foe == null:
		return
	var stands := foe.duplicate() as EnemyDef
	# They only stand there.
	stands.health = 1000000
	stands.powers = []
	stands.phases = []
	stands.shield = 0.0
	stands.pushed = 0.0
	stands.before = EnemyDef.Before.STANDS
	var far := _shortest() + stands.body - 5.0
	for at: Vector2 in [Vector2(far, 0), Vector2(far + 48, -44), Vector2(far + 60, 40)]:
		_fight.join(EnemyBrain.new(stands, at))


func _is_outside(at: Vector2) -> bool:
	return absf(at.x) > 700.0 or absf(at.y) > 500.0


func moves() -> Array[WeaponMove]:
	var result: Array[WeaponMove] = []
	if _hero == null:
		return result
	if is_charged and _hero.kit.charged:
		result.append(_hero.kit.charged)
	elif _hero.kit.moves:
		result = _hero.kit.moves
	else:
		result.append(_hero._usual)
	return result


## Every move reaches somebody who stands here.
func _shortest() -> float:
	var result := 170.0
	for move in moves():
		result = minf(result, _hero.reach_of(move) * (0.7 if move.kind == WeaponMove.Kind.SHOT else 1.0))
	return result


func _farthest() -> float:
	var result: float = without.get("sword_reach", 60.0)
	for move in moves():
		result = maxf(result, minf(_hero.reach_of(move), FAR) + move.lunge * 0.5)
	return result


## The move that is shown right now, and how many seconds of it are over: [number, seconds]
func now() -> Array:
	if _hero == null or _hero._sword_rest <= 0.0:
		return [-1, 0.0]
	var whole := _hero.move.ready + _hero.swing_time(_hero.move) + _hero.rest_time(_hero.move)
	return [moves().find(_hero.move), whole - _hero._sword_rest]


func _process(delta: float) -> void:
	if _hero == null or not is_visible_in_tree():
		return
	delta = minf(delta, 0.05) * speed
	_wait -= delta
	_hero.step(delta, Vector2.ZERO)
	_hero.at += _hero.velocity * delta
	_fight.step(delta)
	if _hero.state == HeroBrain.State.FREE and _wait <= 0.0:
		if is_charged and _hero.kit.charged:
			_hero.is_holding = true
			if _hero.is_charged() and _hero.let_go(Vector2.RIGHT):
				_wait = _hero._sword_rest + 0.5
		elif _hero.swing(Vector2.RIGHT) and _hero._next >= _hero.kit.moves.size():
			# A short pause after each round.
			_wait = _hero._sword_rest + (0.6 if _hero.kit.moves.size() > 1 or only else 0.0)
	if _hero.state == HeroBrain.State.FREE and _hero._sword_rest < 0.15:
		_hero.at = _hero.at.move_toward(Vector2.ZERO, 260.0 * delta)
	queue_redraw()


func zoom() -> float:
	if _dragged == "":
		var far := _farthest()
		var high := maxf(minf(far, 170.0), 85.0)
		for move in moves():
			if move.kind != WeaponMove.Kind.SHOT and move.kind != WeaponMove.Kind.STAB:
				high = maxf(high, _hero.reach_of(move))
		_zoom = minf(size.y / (high * 2.0 + 24.0), size.x / (far + 130.0))
	return _zoom


func _middle() -> Vector2:
	var behind := 34.0
	for move in moves():
		if move.kind == WeaponMove.Kind.SPIN or (move.kind == WeaponMove.Kind.SWING and _hero.angle_of(move) > 200.0):
			behind = maxf(behind, _hero.reach_of(move) + 6.0)
	return Vector2(minf(behind * zoom(), size.x * 0.4), size.y / 2.0)


func _to_view(at: Vector2) -> Vector2:
	return _middle() + at * zoom()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#17131f"))
	if _hero == null:
		return
	var big := zoom()
	var middle := _middle()
	# Ground, one line per cell of the dungeon.
	var cell := DungeonRoom.CELL * big
	for i in range(-6, ceili(size.x / cell) + 1):
		draw_line(Vector2(middle.x + i * cell, 0), Vector2(middle.x + i * cell, size.y), Color(1, 1, 1, 0.05))
	for i in range(-6, 7):
		draw_line(Vector2(0, middle.y + i * cell), Vector2(size.x, middle.y + i * cell), Color(1, 1, 1, 0.05))
	if only == null and without:
		var other := HeroBrain.new(func(key: String) -> Variant: return without.get(key, HeroBrain.USUAL.get(key, 1)))
		FightPainter.shape(self, other, other.next_move(), middle, Vector2.RIGHT, big, Color(1, 1, 1, 0.5), true, 1.5 * unit)
	var shown := only if only else _hero.move if _hero._sword_rest > 0.0 else moves()[0]
	FightPainter.shape(self, _hero, shown, middle if only else _to_view(_hero.at), Vector2.RIGHT, big, BLUE, false, 1.5 * unit)
	for one in _fight.foes:
		var feet := _to_view(one.at + Vector2(0, one.def.body * 0.8))
		if one.def.picture:
			DungeonPainter.draw_figure(self, one.def.picture, feet, one.def.tall * big, FightPainter.tint(one.effects), true)
		else:
			draw_circle(_to_view(one.at), one.def.body * big, Color("#c0483f"))
		FightPainter.effects(self, one.effects, feet, one.def.body * big, one.def.tall * big, big)
	DungeonPainter.draw_figure(self, HERO, _to_view(_hero.at + Vector2(0, 11)), 32.0 * big)
	FightPainter.weapon(self, _hero, _to_view(_hero.at), big)
	for shot in _fight.shots:
		FightPainter.shot(self, shot, _to_view(shot.at), big)
	FightPainter.sights(self, _fight, _to_view, big, get_theme_default_font())
	_draw_handles()


# --- Dots to drag -------------------------------------------------------------


## Name of the setting -> where its dot is.
func handles() -> Dictionary[String, Vector2]:
	var result: Dictionary[String, Vector2] = {}
	if only == null or _hero == null or not can_change:
		return result
	var reach := _hero.reach_of(only) * zoom()
	var middle := _middle()
	result["reach"] = middle + Vector2(reach, 0)
	match only.kind:
		WeaponMove.Kind.SWING:
			result["angle"] = middle + Vector2.from_angle(-deg_to_rad(_hero.angle_of(only)) / 2.0) * reach
		WeaponMove.Kind.STAB:
			result["wide"] = middle + Vector2(reach * 0.5, -only.wide / 2.0 * zoom())
		WeaponMove.Kind.SHOT:
			if only.shots > 1 and only.spread < 360.0:
				result["spread"] = middle + Vector2.from_angle(-deg_to_rad(only.spread) / 2.0) * minf(reach, 120.0 * zoom())
			if only.blast > 0.0:
				result["blast"] = middle + Vector2(reach, -only.blast * zoom())
	return result


func _draw_handles() -> void:
	var dots := handles()
	for key in dots:
		var wide := (7.0 if key == _over or key == _dragged else 5.0) * unit
		draw_circle(dots[key], wide + 1.5 * unit, Color("#2b2130"))
		draw_circle(dots[key], wide, Color.WHITE)
	var told := _dragged if _dragged else _over
	if not dots.has(told):
		return
	var words := ""
	match told:
		"reach":
			words = "Reaches %d px" % roundi(_hero.reach_of(only))
		"angle":
			words = "%d° wide" % roundi(_hero.angle_of(only))
		"wide":
			words = "%d px wide" % roundi(only.wide)
		"spread":
			words = "%d° spread" % roundi(only.spread)
		"blast":
			words = "Blast of %d px" % roundi(only.blast)
	var font := get_theme_default_font()
	var letters := get_theme_default_font_size()
	var at := dots[told] + Vector2(12, -8) * unit
	at.x = minf(at.x, size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x - 4)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(6 * unit), Color("#2b2130"))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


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
	if only == null:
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
			_drag(event.position - _middle())
		else:
			_over = _handle_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over or _dragged else Control.CURSOR_ARROW


func _drag(way: Vector2) -> void:
	var pixels := way.length() / zoom()
	var wide := rad_to_deg(absf(way.angle())) * 2.0
	match _dragged:
		"reach":
			if only.kind == WeaponMove.Kind.SHOT:
				shape_changed.emit("shot_reach", maxf(snappedf(pixels, 5.0), 30.0))
			else:
				shape_changed.emit("reach", maxf(snappedf(pixels / maxf(_hero.numbers["sword_reach"], 1.0), 0.05), 0.2))
		"angle":
			shape_changed.emit("angle", clampf(snappedf(minf(wide, 350.0) / maxf(_hero.numbers["sword_angle"], 1.0), 0.05), 0.1, 10.0))
		"wide":
			shape_changed.emit("wide", clampf(snappedf(absf(way.y) / zoom() * 2.0, 1.0), 4.0, 200.0))
		"spread":
			shape_changed.emit("spread", clampf(snappedf(wide, 5.0), 0.0, 355.0))
		"blast":
			shape_changed.emit("blast", maxf(snappedf(absf(way.y) / zoom(), 5.0), 5.0))
