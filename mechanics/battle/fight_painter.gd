@tool
class_name FightPainter
## Draws what happens in a fight: weapons, shots, places on the floor, blasts, numbers and effects.
## The game and the trials in the editor use the same drawing.

const SWORD := preload("res://mechanics/hero/sword.svg")
const DARK := Color("#2b2130")


# --- The weapon of the player -------------------------------------------------


## at: the middle of the player on the canvas. zoom: size of a pixel of the game.
static func weapon(on: CanvasItem, who: HeroBrain, at: Vector2, zoom := 1.0, picture: Texture2D = null) -> void:
	var held := picture if picture else who.kit.held if who.kit.held else SWORD
	if who.charge > 0.12 and who.kit.charged:
		_charging(on, who, at, zoom, held)
		return
	if who.state != HeroBrain.State.SWING and who.state != HeroBrain.State.READY:
		return
	var move := who.move
	var done := 0.0
	if who.state == HeroBrain.State.SWING:
		done = clampf(who.time / who.swing_time(move), 0.0, 1.0)
	var back := clampf(who.time / maxf(move.ready, 0.01), 0.0, 1.0) if who.state == HeroBrain.State.READY else 1.0
	strike(on, who, move, at, who.facing, done, back, zoom, held)


## done: 0 - 1 of the strike; 0 and drawn: how far it is drawn back, 0 - 1.
static func strike(on: CanvasItem, who: HeroBrain, move: WeaponMove, at: Vector2, facing: Vector2, done: float, drawn: float, zoom: float, held: Texture2D) -> void:
	var turn := facing.angle()
	var light := Color(1, 1, 1, 0.35)
	match move.kind:
		WeaponMove.Kind.SHOT:
			_hold(on, held, at, turn, (18.0 - 6.0 * drawn * (1.0 - done)) * zoom, 40.0 * zoom)
		WeaponMove.Kind.STAB:
			var reach := who.reach_of(move) * zoom
			# Quickly out, slower back.
			var out := sin(pow(done, 0.6) * PI) if done > 0.0 else -0.2 * drawn
			if out > 0.0:
				var side := facing.orthogonal() * move.wide / 2.0 * zoom
				on.draw_colored_polygon([at + side * 0.4, at - side * 0.4, at - side + facing * reach * out, at + side + facing * reach * out], light)
			_hold(on, held, at, turn, reach * (0.15 + 0.85 * maxf(out, 0.0)) - reach * 0.6 * 0.5 + reach * minf(out, 0.0), reach * 0.7)
		_:
			var reach := who.reach_of(move) * zoom
			var wide := deg_to_rad(who.angle_of(move))
			var side := -1.0 if move.back else 1.0
			var from := turn - side * wide / 2.0
			var now := from + side * wide * done - (side * 0.35 * drawn if done <= 0.0 else 0.0)
			if done > 0.03:
				on.draw_arc(at, reach * 0.8, from, from + side * wide * done, 32, light, reach * 0.36)
			on.draw_set_transform(at, now + PI / 2.0)
			var tall := reach * 0.85
			on.draw_texture_rect(held, Rect2(-tall / 6.0, -reach, tall / 3.0, tall), false)
			on.draw_set_transform(Vector2.ZERO)


## Upright pictures, pointing in a direction. from: where its lower end is.
static func _hold(on: CanvasItem, held: Texture2D, at: Vector2, turn: float, from: float, tall: float) -> void:
	on.draw_set_transform(at, turn + PI / 2.0)
	on.draw_texture_rect(held, Rect2(-tall / 6.0, -from - tall / 2.0, tall / 3.0, tall), false)
	on.draw_set_transform(Vector2.ZERO)


## A ring that closes; then the weapon shines.
static func _charging(on: CanvasItem, who: HeroBrain, at: Vector2, zoom: float, held: Texture2D) -> void:
	var part := clampf(who.charge / maxf(who.kit.charge_time, 0.05), 0.0, 1.0)
	var color := Color("#fff1a8") if part >= 1.0 else Color(1, 1, 1, 0.7)
	_hold(on, held, at - who.facing * 6.0 * part * zoom, who.facing.angle(), 16.0 * zoom, 44.0 * zoom)
	on.draw_arc(at, 24.0 * zoom, -PI / 2.0, -PI / 2.0 + TAU * part, 32, color, 3.0 * zoom, true)


## The surface a move hits; for the editor.
static func shape(on: CanvasItem, who: HeroBrain, move: WeaponMove, at: Vector2, facing: Vector2, zoom: float, color: Color, dashed := false, width := 1.5) -> void:
	var reach := who.reach_of(move) * zoom
	var points := PackedVector2Array()
	match move.kind:
		WeaponMove.Kind.STAB:
			var side := facing.orthogonal() * move.wide / 2.0 * zoom
			points = [at + side, at + side + facing * reach, at - side + facing * reach, at - side, at + side]
		WeaponMove.Kind.SHOT:
			for way in FightShot.ways(facing, move.shots, move.spread):
				var side := way.orthogonal() * maxf(move.shot_size, 2.0) * zoom
				if dashed:
					on.draw_dashed_line(at, at + way * reach, color, width, width * 4.0)
				else:
					on.draw_colored_polygon([at + side, at + side + way * reach, at - side + way * reach, at - side], Color(color, 0.12))
					on.draw_line(at, at + way * reach, Color(color, 0.6), width, true)
				if move.blast > 0.0:
					on.draw_arc(at + way * reach, move.blast * zoom, 0, TAU, 40, Color(color, 0.7), width, true)
			return
		_:
			var wide := deg_to_rad(who.angle_of(move))
			var whole := wide >= TAU - 0.01
			if not whole:
				points.append(at)
			for i in 41:
				points.append(at + facing.rotated(lerpf(-wide / 2.0, wide / 2.0, i / 40.0)) * reach)
			if not whole:
				points.append(at)
	if dashed:
		for i in points.size() - 1:
			on.draw_dashed_line(points[i], points[i + 1], color, width, width * 3.0)
		return
	if points.size() > 3:
		on.draw_colored_polygon(points.slice(0, -1), Color(color, 0.12))
	on.draw_polyline(points, color, width, true)


# --- Shots --------------------------------------------------------------------


static func shot(on: CanvasItem, one: FightShot, at: Vector2, zoom := 1.0) -> void:
	shot_of(on, one.picture, one.size, one.color, at, one.way, zoom)


static func shot_of(on: CanvasItem, picture: Texture2D, size: float, color: Color, at: Vector2, way: Vector2, zoom := 1.0) -> void:
	if picture:
		var tall := size * 2.0 * zoom
		var side := picture.get_size() * tall / picture.get_height()
		on.draw_set_transform(at, way.angle())
		on.draw_texture_rect(picture, Rect2(-side / 2.0, side), false)
		on.draw_set_transform(Vector2.ZERO)
	else:
		on.draw_line(at - way * size * 2.2 * zoom, at, Color(color, 0.35), size * 1.1 * zoom)
		on.draw_circle(at, size * zoom, DARK)
		on.draw_circle(at, size * zoom * 0.75, color)
		on.draw_circle(at - Vector2(size, size) * 0.2 * zoom, size * zoom * 0.3, Color(1, 1, 1, 0.6))


# --- Places on the floor ------------------------------------------------------


## to_view: (Vector2) -> Vector2
static func marks(on: CanvasItem, fight: Fight, to_view: Callable, zoom := 1.0) -> void:
	for one in fight.marks:
		var at: Vector2 = to_view.call(one["at"])
		var color: Color = fight.color_of(one["damage_kind"]) if one["damage_kind"] else EnemyLists.RED
		if one["is_hot"]:
			place(on, at, one["radius"] * zoom, 1.0, color, true)
		else:
			place(on, at, one["radius"] * zoom, 1.0 - one["left"] / one["whole"], color)


## ready: 0 - 1. hot: it keeps hurting.
static func place(on: CanvasItem, at: Vector2, radius: float, ready: float, color: Color, hot := false) -> void:
	if radius < 1.0:
		return
	on.draw_circle(at, radius, Color(color, 0.4 if hot else 0.16))
	if not hot and ready > 0.02:
		on.draw_circle(at, radius * ready, Color(color, 0.3))
	on.draw_arc(at, radius, 0, TAU, 40, Color(color, 0.8), 1.5, true)


# --- Blasts, lightning, numbers -----------------------------------------------


static func sights(on: CanvasItem, fight: Fight, to_view: Callable, zoom := 1.0, font: Font = null) -> void:
	for one in fight.sights:
		var part: float = 1.0 - one["left"] / one["whole"]
		var at: Vector2 = to_view.call(one["at"])
		var color: Color = one["color"]
		match one["kind"]:
			"blast":
				var radius: float = one["radius"] * zoom * (0.4 + 0.6 * sqrt(part))
				on.draw_circle(at, radius, Color(color, 0.35 * (1.0 - part)))
				on.draw_arc(at, radius, 0, TAU, 40, Color(color, 1.0 - part), 4.0 * zoom, true)
			"bolt":
				_bolt(on, at, to_view.call(one["to"]), Color(color, 1.0 - part * 0.7), zoom)
			"text":
				_number(on, font, one, at - Vector2(0, one["rises"] * part * zoom), 1.0 - maxf(part - 0.6, 0.0) * 2.5, zoom)


static func _bolt(on: CanvasItem, from: Vector2, to: Vector2, color: Color, zoom: float) -> void:
	var points := PackedVector2Array([from])
	var side := from.direction_to(to).orthogonal()
	var parts := maxi(ceili(from.distance_to(to) / (18.0 * zoom)), 2)
	for i in range(1, parts):
		points.append(from.lerp(to, float(i) / parts) + side * randf_range(-7.0, 7.0) * zoom)
	points.append(to)
	on.draw_polyline(points, Color(color, color.a * 0.4), 6.0 * zoom, true)
	on.draw_polyline(points, color.lightened(0.5), 2.0 * zoom, true)


static func _number(on: CanvasItem, font: Font, one: Dictionary, at: Vector2, alpha: float, zoom: float) -> void:
	if font == null:
		font = ThemeDB.fallback_font
	var letters := maxi(roundi(one["size"] * zoom), 8)
	var wide := font.get_string_size(one["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	at.x -= wide / 2.0
	on.draw_string_outline(font, at, one["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, maxi(letters / 4, 3), Color(DARK, alpha))
	on.draw_string(font, at, one["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(one["color"], alpha))


# --- Effects on somebody ------------------------------------------------------


## The color of the picture of somebody with these effects.
static func tint(effects: EffectsOn) -> Color:
	var result := Color.WHITE
	for one in effects.active:
		result = result.lerp(one["def"].color, 0.45)
	return result


## Small dots that rise, one color for each effect, and icons over the head.
static func effects(on: CanvasItem, who: EffectsOn, feet: Vector2, wide: float, tall: float, zoom := 1.0) -> void:
	if who.active.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var x := feet.x - (who.active.size() - 1) * 9.0 * zoom
	for number in who.active.size():
		var one := who.active[number]
		var def: EffectDef = one["def"]
		for i in 5:
			var part := fposmod(now * 0.9 + i * 0.2 + number * 0.07, 1.0)
			var at := feet + Vector2(sin(i * 2.4 + number) * wide * 0.8, -tall * part)
			on.draw_circle(at, (3.2 - 2.0 * part) * zoom, Color(def.color, 0.85 * (1.0 - part)))
		var place := Vector2(x + number * 18.0 * zoom, feet.y - tall - 12.0 * zoom)
		if def.icon:
			on.draw_texture_rect(def.icon, Rect2(place - Vector2(8, 8) * zoom, Vector2(16, 16) * zoom), false)
		else:
			on.draw_circle(place, 5.0 * zoom, DARK)
			on.draw_circle(place, 3.8 * zoom, def.color)
		if one["count"] > 1:
			for i in one["count"]:
				on.draw_circle(place + Vector2((i - (one["count"] - 1) / 2.0) * 4.0, 11.0) * zoom, 1.5 * zoom, def.color)


## The light on the floor around an enemy of a high rank, and a sign over one that does not know about the player.
static func aura(on: CanvasItem, foe: EnemyBrain, feet: Vector2, zoom := 1.0) -> void:
	var glow: Color = MadeLists.value(EnemyLists.RANKS, foe.def.rank, "glow")
	if glow.a > 0.0:
		var wide := (foe.def.body + 9.0 + sin(Time.get_ticks_msec() / 250.0) * 1.5) * zoom
		on.draw_circle(feet, wide, Color(glow, glow.a * 0.25))
		on.draw_arc(feet, wide, 0, TAU, 40, Color(glow, glow.a * 0.7), 2.0 * zoom, true)
	var sign: String = foe.def.idle("sign") if foe.state == EnemyBrain.State.CALM else ""
	if sign:
		var up := fposmod(Time.get_ticks_msec() / 1400.0, 1.0)
		on.draw_string(ThemeDB.fallback_font, feet - Vector2(0, foe.def.high() + 6.0 + 12.0 * up) * zoom, sign, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(roundi(16.0 * zoom), 6), Color(1, 1, 1, 1.0 - up))


## Its health, and where its next phases begin. calm: it has not been hit yet.
static func health_bar(on: CanvasItem, foe: EnemyBrain, feet: Vector2, zoom := 1.0, everything := false) -> void:
	var shown: String = MadeLists.value(EnemyLists.RANKS, foe.def.rank, "bar")
	if not everything and (shown in ["screen", "none"] or shown == "hurt" and foe.health >= foe.def.most_health()) or foe.state == EnemyBrain.State.DEAD:
		return
	var wide := maxf(foe.def.body * 2.2, 30.0) * zoom
	var box := Rect2(feet.x - wide / 2.0, feet.y - (foe.def.high() + 12.0) * zoom, wide, 5.0 * zoom)
	on.draw_rect(box.grow(1.5 * zoom), DARK)
	on.draw_rect(Rect2(box.position, Vector2(wide * clampf(float(foe.health) / foe.def.most_health(), 0.0, 1.0), box.size.y)), MadeLists.value(EnemyLists.RANKS, foe.def.rank, "color"))
	if everything:
		for phase: EnemyPhase in foe.def.phases:
			if phase:
				var x := box.position.x + box.size.x * phase.below
				on.draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), Color.WHITE, 1.0)


## The shield of an enemy.
static func shield(on: CanvasItem, foe: EnemyBrain, at: Vector2, zoom := 1.0) -> void:
	if foe.shield() <= 0.0 or foe.state in [EnemyBrain.State.DEAD, EnemyBrain.State.CALM]:
		return
	var up := foe.is_shielded(-foe.facing)
	var half := deg_to_rad(minf(foe.shield(), 359.0)) / 2.0
	on.draw_arc(at, (foe.def.body + 7.0) * zoom, foe.facing.angle() - half, foe.facing.angle() + half, 32, Color(0.75, 0.85, 1.0, 0.9 if up else 0.15), 3.5 * zoom, true)
