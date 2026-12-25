@tool
extends Control
## The fight, drawn and playable: click into it, then WASD, left mouse, right mouse as in the game.

signal ended(text: String)

const Trial = preload("res://mechanics/enemies/trial_fight.gd")
const HERO := preload("res://mechanics/hero/hero.svg")
const Hero := preload("res://mechanics/hero/hero.gd")
const Shot := preload("res://mechanics/enemies/shot.gd")

var trial: Trial
var playing := false
var speed := 1.0
var unit := 1.0

var _told := false
var _steps := 0.0
var _full := 1.0


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL


func start(waves: Array[Array], skill: Trial.Skill, numbers: Dictionary) -> void:
	trial = Trial.new(waves, skill, numbers)
	_full = maxf(trial.hero.health, 1.0)
	playing = true
	_told = false
	queue_redraw()


func _process(delta: float) -> void:
	if trial == null or not playing or not is_visible_in_tree():
		return
	delta = minf(delta, 0.05) * speed
	_steps += delta
	var wish := Vector2.ZERO
	if trial.skill == Trial.Skill.PERSON and has_focus():
		wish = Vector2(
			float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT)),
			float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP))).limit_length()
	if not trial.is_over():
		trial.step(delta, wish)
	elif not _told:
		_told = true
		var text := "Won in %.0f s." % trial.time if trial.is_won() else "Too long." if trial.hero.health > 0 else "The player fell after %.0f s." % trial.time
		ended.emit("%s Health lost: %d." % [text, trial.lost_health()])
	queue_redraw()


static func _down(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)


func _zoom() -> float:
	return maxf(minf(size.x / (Trial.AREA.size.x + 20), size.y / (Trial.AREA.size.y + 20)), 0.05)


func to_view(at: Vector2) -> Vector2:
	return size / 2.0 + (at - Trial.AREA.get_center()) * _zoom()


func to_fight(at: Vector2) -> Vector2:
	return (at - size / 2.0) / _zoom() + Trial.AREA.get_center()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#120e17"))
	var zoom := _zoom()
	var ground := Rect2(to_view(Trial.AREA.position), Trial.AREA.size * zoom)
	draw_rect(ground.grow(6 * zoom), Color("#4c4560"))
	draw_rect(ground, Color("#6b6478"))
	var cell := DungeonRoom.CELL * zoom
	for i in range(1, ceili(ground.size.x / cell)):
		draw_line(ground.position + Vector2(i * cell, 0), ground.position + Vector2(i * cell, ground.size.y), Color("#5a5367"))
	for i in range(1, ceili(ground.size.y / cell)):
		draw_line(ground.position + Vector2(0, i * cell), ground.position + Vector2(ground.size.x, i * cell), Color("#5a5367"))
	if trial == null:
		return
	for foe in trial.foes:
		if foe.attack and foe.state in [EnemyBrain.State.READY, EnemyBrain.State.HIT]:
			AttackPainter.draw(self, foe.attack, to_view(foe.at), foe.facing, foe.def.body, foe.readiness(), foe.state == EnemyBrain.State.HIT, zoom)
	# Those farther up stand behind.
	var order: Array[Array] = [[trial.hero.at.y, null]]
	for foe in trial.foes:
		order.append([foe.at.y, foe])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for pair in order:
		if pair[1]:
			_draw_foe(pair[1], zoom)
		else:
			_draw_hero(zoom)
	for shot in trial.shots:
		draw_set_transform(to_view(shot["at"]), shot["way"].angle())
		Shot.draw_shot(self, shot["attack"], Vector2.ZERO, zoom)
		draw_set_transform(Vector2.ZERO)
	_bar(Rect2(10 * unit, 10 * unit, 150 * unit, 10 * unit), trial.hero.health / _full, Color("#6fbf5e"))
	if trial.skill == Trial.Skill.PERSON and not has_focus():
		var font := get_theme_default_font()
		var words := "Click here to play: WASD, left mouse: sword, right mouse: dodge"
		var letters := get_theme_default_font_size()
		var at := Vector2((size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x) / 2.0, size.y - 14 * unit)
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, roundi(6 * unit), Color("#2b2130"))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)


func _bar(box: Rect2, part: float, color: Color) -> void:
	draw_rect(box.grow(1.5 * unit), Color("#2b2130"))
	draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(part, 0.0, 1.0), box.size.y)), color)


func _draw_foe(foe: EnemyBrain, zoom: float) -> void:
	var dead := foe.state == EnemyBrain.State.DEAD
	var color := Color(1, 1, 1, 0.25) if dead else Color(1.8, 1.8, 1.8) if foe.state == EnemyBrain.State.STUNNED else Color.WHITE
	var hop := absf(sin(_steps * 12.0)) * 3.0 if foe.velocity.length() > 8.0 else 0.0
	var feet := to_view(foe.at + Vector2(0, foe.def.body * 0.8 - hop))
	if foe.picture():
		DungeonPainter.draw_figure(self, foe.picture(), feet, foe.def.tall * zoom * (0.3 if dead else 1.0), color, foe.facing.x < 0.0)
	else:
		draw_circle(to_view(foe.at), foe.def.body * zoom, Color("#c0483f") * color)
	if not dead:
		var wide := maxf(foe.def.body * 2.2, 30.0) * zoom
		_bar(Rect2(feet.x - wide / 2.0, feet.y - foe.def.tall * zoom - 10 * zoom, wide, 5 * zoom), float(foe.health) / foe.def.health, Color("#e0564b"))


func _draw_hero(zoom: float) -> void:
	var hero := trial.hero
	var hop := absf(sin(_steps * 14.0)) * 4.0 if hero.velocity.length() > 8.0 else 0.0
	var color := Color(1, 1, 1, 0.45) if hero.is_safe() and hero.health > 0 else Color.WHITE
	DungeonPainter.draw_figure(self, HERO, to_view(hero.at + Vector2(0, 11.0 - hop)), (12.0 if hero.health <= 0 else 32.0) * zoom * (0.8 if hero.state == HeroBrain.State.DODGE else 1.0), color, hero.facing.x < 0.0)
	Hero.draw_sword_on(self, hero, to_view(hero.at), zoom)


func _gui_input(event: InputEvent) -> void:
	if trial == null or trial.skill != Trial.Skill.PERSON:
		return
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		if not has_focus():
			grab_focus()
		elif trial.is_over():
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			trial.hero.swing(to_fight(event.position) - trial.hero.at)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			trial.hero.dodge(trial.hero.velocity)
	elif event is InputEventKey:
		# The editor must not take these as its own shortcuts.
		if event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_J, KEY_K]:
			accept_event()
			if event.pressed and not event.echo and not trial.is_over():
				if event.physical_keycode in [KEY_SPACE, KEY_K]:
					trial.hero.dodge(trial.hero.velocity)
				elif event.physical_keycode == KEY_J:
					trial.hero.swing()
