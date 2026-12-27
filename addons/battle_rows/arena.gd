@tool
extends Control
## A fight, drawn and playable with the rules of the game: click into it, then WASD, left mouse, right mouse.

signal ended(text: String)

const Trial = preload("res://mechanics/enemies/trial_fight.gd")
const HERO := preload("res://mechanics/hero/hero.svg")

var trial: Trial
var playing := false
var speed := 1.0
var unit := 1.0

var _told := false
var _steps := 0.0
var _full := 1.0
## What an enemy says when a phase begins, and how long it is still shown.
var _words := ""
var _words_left := 0.0


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL


func start(waves: Array[Array], skill: Trial.Skill, numbers: Dictionary) -> void:
	trial = Trial.new(waves, skill, numbers, true)
	trial.fight.told.connect(_on_told)
	_full = maxf(trial.hero.health, 1.0)
	playing = true
	_told = false
	_words_left = 0.0
	queue_redraw()


func _on_told(text: String) -> void:
	_words = text
	_words_left = 2.0


func _process(delta: float) -> void:
	if trial == null or not playing or not is_visible_in_tree():
		return
	delta = minf(delta, 0.05) * speed
	_steps += delta
	_words_left -= delta
	var wish := Vector2.ZERO
	if trial.skill == Trial.Skill.PERSON and has_focus():
		wish = Vector2(
			float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT)),
			float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP))).limit_length()
		if trial.hero.charge > 0.1:
			trial.hero.facing = (to_fight(get_local_mouse_position()) - trial.hero.at).normalized()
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
	FightPainter.marks(self, trial.fight, to_view, zoom)
	for foe in trial.foes:
		if foe.attack and foe.state in [EnemyBrain.State.READY, EnemyBrain.State.HIT]:
			AttackPainter.draw(self, foe.attack, to_view(foe.at), foe.facing, foe.def.body, foe.readiness(), foe.state == EnemyBrain.State.HIT, zoom)
			if foe.is_in_air():
				FightPainter.place(self, to_view(foe.goal), foe.attack.reach * zoom, clampf(foe.time / maxf(foe.attack.hit_time, 0.01), 0.0, 1.0), AttackPainter.RED)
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
	for shot in trial.fight.shots:
		FightPainter.shot(self, shot, to_view(shot.at), zoom)
	FightPainter.sights(self, trial.fight, to_view, zoom, get_theme_default_font())
	_bar(Rect2(10 * unit, 10 * unit, 150 * unit, 10 * unit), trial.hero.health / _full, Color("#6fbf5e"))
	if _words_left > 0.0:
		_say(_words, 34 * unit, get_theme_default_font_size() * 1.3)
	if trial.skill == Trial.Skill.PERSON and not has_focus():
		_say("Click here to play: WASD, left mouse: strike, hold it: charged, right mouse: dodge", size.y - 14 * unit, get_theme_default_font_size())


func _say(words: String, y: float, letters: float) -> void:
	var font := get_theme_default_font()
	var tall := roundi(letters)
	var at := Vector2((size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x) / 2.0, y)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, roundi(6 * unit), Color("#2b2130"))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall)


func _bar(box: Rect2, part: float, color: Color) -> void:
	draw_rect(box.grow(1.5 * unit), Color("#2b2130"))
	draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(part, 0.0, 1.0), box.size.y)), color)


func _draw_foe(foe: EnemyBrain, zoom: float) -> void:
	var dead := foe.state == EnemyBrain.State.DEAD
	if foe.is_hidden() and foe.picture() == null:
		# In the game nobody sees it; whoever makes it wants to know where it is.
		draw_arc(to_view(foe.at), foe.def.body * zoom, 0, TAU, 24, Color(1, 1, 1, 0.3), 1.0, true)
		return
	var color := Color(1, 1, 1, 0.25) if dead else Color(1.8, 1.8, 1.8) if foe.state == EnemyBrain.State.STUNNED else Color(1.7, 1.2, 1.2) if foe.state == EnemyBrain.State.CHANGES else FightPainter.tint(foe.effects)
	var hop := absf(sin(_steps * 12.0)) * 3.0 if foe.velocity.length() > 8.0 and not foe.is_in_air() else 0.0
	var ground := to_view(foe.at + Vector2(0, foe.def.body * 0.8))
	var feet := ground - Vector2(0, hop + foe.height() * 70.0) * zoom
	if foe.picture():
		DungeonPainter.draw_figure(self, foe.picture(), feet, foe.def.tall * zoom * (0.3 if dead else 1.0), color, foe.facing.x < 0.0)
	else:
		draw_circle(to_view(foe.at), foe.def.body * zoom, Color("#c0483f") * color)
	if dead:
		return
	FightPainter.shield(self, foe, to_view(foe.at), zoom)
	FightPainter.effects(self, foe.effects, ground, foe.def.body * zoom, foe.def.tall * zoom, zoom)
	var wide := maxf(foe.def.body * 2.2, 30.0) * zoom
	var box := Rect2(feet.x - wide / 2.0, feet.y - foe.def.tall * zoom - 10 * zoom, wide, 5 * zoom)
	_bar(box, float(foe.health) / foe.def.health, Color("#e0564b"))
	# Where its next phases begin.
	for phase: EnemyPhase in foe.def.phases:
		if phase:
			var x := box.position.x + box.size.x * phase.below
			draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), Color.WHITE, 1.0)


func _draw_hero(zoom: float) -> void:
	var hero := trial.hero
	var hop := absf(sin(_steps * 14.0)) * 4.0 if hero.velocity.length() > 8.0 else 0.0
	var color := FightPainter.tint(hero.effects)
	if hero.is_safe() and hero.health > 0:
		color.a = 0.45
	DungeonPainter.draw_figure(self, HERO, to_view(hero.at + Vector2(0, 11.0 - hop)), (12.0 if hero.health <= 0 else 32.0) * zoom * (0.8 if hero.state == HeroBrain.State.DODGE else 1.0), color, hero.facing.x < 0.0)
	FightPainter.weapon(self, hero, to_view(hero.at), zoom)
	FightPainter.effects(self, hero.effects, to_view(hero.at + Vector2(0, 11)), 13.0 * zoom, 32.0 * zoom, zoom)


func _gui_input(event: InputEvent) -> void:
	if trial == null or trial.skill != Trial.Skill.PERSON:
		return
	var hero := trial.hero
	if event is InputEventMouseButton:
		accept_event()
		if event.pressed and not has_focus():
			grab_focus()
		elif trial.is_over():
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_press(event.pressed, to_fight(event.position) - hero.at)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			hero.dodge(hero.velocity)
	elif event is InputEventKey:
		# The editor must not take these as its own shortcuts.
		if event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_J, KEY_K]:
			accept_event()
			if event.echo or trial.is_over():
				return
			if event.physical_keycode == KEY_J:
				_press(event.pressed, Vector2.ZERO)
			elif event.pressed and event.physical_keycode in [KEY_SPACE, KEY_K]:
				hero.dodge(hero.velocity)


func _press(down: bool, way: Vector2) -> void:
	if down:
		trial.hero.swing(way)
		trial.hero.is_holding = true
	else:
		trial.hero.let_go(way)
