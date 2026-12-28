@tool
class_name AttackPainter
## Draws where an attack hits: a red surface that fills up while the enemy gets ready.
## The game and the Enemies screen use the same drawing.


## at: the enemy. ready: 0 - 1. hitting: it hits right now. zoom: size of a pixel of the game.
static func draw(on: CanvasItem, attack: EnemyAttack, at: Vector2, facing: Vector2, body: float, ready: float, hitting: bool, zoom := 1.0) -> void:
	var does := attack.does()
	var red := attack.warning_color()
	var warning: String = MadeLists.value(EnemyLists.ATTACKS, attack.kind, "warning")
	if does == EnemyAttack.Kind.JUMP:
		# Where it lands is shown by the one who knows it.
		return
	if warning == "none" and not hitting:
		return
	if does in [EnemyAttack.Kind.GROUND, EnemyAttack.Kind.SUMMON, EnemyAttack.Kind.BLINK, EnemyAttack.Kind.HEAL]:
		if ready > 0.0:
			on.draw_arc(at, (body + 10.0) * zoom, -PI / 2.0, -PI / 2.0 + TAU * ready, 40, red, 3.0 * zoom, true)
		if does == EnemyAttack.Kind.HEAL:
			_edge(on, at, attack.reach * zoom, 0.0, TAU, Color(red, 0.4))
		return
	var edge := Color(red, 0.75)
	var full := Color(red, 0.5 if hitting else 0.16)
	var fill := Color(red, 0.28)
	if not hitting and warning == "edge":
		full.a = 0.0
		fill.a = 0.0
	elif not hitting and warning == "blinks":
		# Quicker and quicker.
		full.a = 0.4 if fmod(ready * ready * 9.0, 1.0) > 0.5 else 0.08
		fill.a = 0.0
	var turn := facing.angle()
	match does:
		EnemyAttack.Kind.SWING, EnemyAttack.Kind.CIRCLE:
			var wide := deg_to_rad(attack.angle) if does == EnemyAttack.Kind.SWING else TAU
			_piece(on, at, attack.reach * zoom, turn, wide, full)
			if ready > 0.0 and not hitting:
				_piece(on, at, attack.reach * zoom * ready, turn, wide, fill)
			_edge(on, at, attack.reach * zoom, turn, wide, edge)
		EnemyAttack.Kind.DASH:
			if hitting:
				return
			_lane(on, at, facing, (attack.reach + body) * zoom, body * zoom, full, edge if warning == "edge" else Color(0, 0, 0, 0))
			if ready > 0.0:
				_lane(on, at, facing, (attack.reach + body) * zoom * ready, body * zoom, fill)
		EnemyAttack.Kind.BEAM:
			var half := maxf(attack.shot_size, 1.0) * zoom
			_lane(on, at, facing, (attack.reach + body) * zoom, half, Color(red, 0.55) if hitting else full, edge if warning == "edge" else Color(0, 0, 0, 0))
			if hitting:
				_lane(on, at, facing, (attack.reach + body) * zoom, half * 0.45, Color(1, 1, 1, 0.85))
			elif ready > 0.0:
				_lane(on, at, facing, (attack.reach + body) * zoom, half * ready, fill)
		EnemyAttack.Kind.SHOT:
			if hitting:
				return
			for way in attack.shot_ways(facing):
				_lane(on, at, way, minf(attack.reach, 90.0) * zoom, maxf(attack.shot_size, 2.0) * zoom, full, edge if warning == "edge" else Color(0, 0, 0, 0))
				if ready > 0.0:
					_lane(on, at, way, minf(attack.reach, 90.0) * zoom * ready, maxf(attack.shot_size, 2.0) * zoom, fill)


static func _piece(on: CanvasItem, at: Vector2, radius: float, turn: float, wide: float, color: Color) -> void:
	if radius < 1.0 or color.a <= 0.0:
		return
	if wide >= TAU - 0.01:
		on.draw_circle(at, radius, color)
		return
	if wide < 0.02:
		return
	var points := PackedVector2Array([at])
	for i in 25:
		points.append(at + Vector2.from_angle(turn - wide / 2.0 + wide * i / 24.0) * radius)
	on.draw_colored_polygon(points, color)


static func _edge(on: CanvasItem, at: Vector2, radius: float, turn: float, wide: float, color: Color) -> void:
	on.draw_arc(at, radius, turn - wide / 2.0, turn + wide / 2.0, 40, color, 1.5, true)
	if wide < TAU - 0.01:
		for side: float in [-0.5, 0.5]:
			on.draw_line(at, at + Vector2.from_angle(turn + wide * side) * radius, color, 1.5, true)


static func _lane(on: CanvasItem, at: Vector2, way: Vector2, far: float, half: float, color: Color, edge := Color(0, 0, 0, 0)) -> void:
	var side := way.orthogonal() * half
	var points := PackedVector2Array([at + side, at + side + way * far, at - side + way * far, at - side])
	if color.a > 0.0 and far > 0.5 and half > 0.1:
		on.draw_colored_polygon(points, color)
	if edge.a > 0.0:
		points.append(at + side)
		on.draw_polyline(points, edge, 1.5, true)
