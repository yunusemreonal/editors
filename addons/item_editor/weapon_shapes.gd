@tool
extends RefCounted
## Shapes made of pieces, for own weapon parts: drawing them as SVG, and taking an SVG apart into pieces.
## A piece is {"points": [[x, y, in x, in y, out x, out y], ...], "closed": true, "paint": "metal", "edge": true, "wide": 2.0, "mirror": ""}.
## The in and out numbers are the handles of a curve, seen from the point; all 0: a corner. x 12 is the middle of the weapon.

const MIDDLE := 12.0
const PAINTS := {"metal": "Head", "dark": "Head, darker", "bright": "Head, lighter", "trim": "Fittings", "grip": "Grip", "grip_dark": "Grip, darker", "glow": "Light", "glow_bright": "Light, brighter", "line": "Outline"}
const MIRRORS := {"": "No", "whole": "One shape, both sides alike", "twice": "Once more on the other side"}


static func piece(points: Array, paint := "metal", mirror := "") -> Dictionary:
	return {"points": points, "closed": true, "paint": paint, "edge": true, "wide": 2.0, "mirror": mirror}


## The points of a piece with what mirroring adds: one or two lists.
static func outlines(one: Dictionary) -> Array[Array]:
	var points: Array = one["points"]
	var mirrored := points.map(func(p: Array) -> Array: return [2.0 * MIDDLE - p[0], p[1], -p[4], p[5], -p[2], p[3]])
	mirrored.reverse()
	match one.get("mirror", ""):
		"whole":
			# Points in the middle are there only once.
			var result := points.duplicate()
			for at in mirrored.size():
				if absf(mirrored[at][0] - MIDDLE) > 0.05 or at > 0 and at < mirrored.size() - 1:
					result.append(mirrored[at])
			return [result]
		"twice":
			return [points, mirrored]
	return [points]


static func path_of(points: Array, closed: bool, place: Transform2D) -> String:
	if points.is_empty():
		return ""
	var result := "M" + _pair(place * Vector2(points[0][0], points[0][1]))
	for at in range(1, points.size() + (1 if closed else 0)):
		var before: Array = points[at - 1]
		var now: Array = points[at % points.size()]
		var out := Vector2(before[4], before[5])
		var into := Vector2(now[2], now[3])
		var to := Vector2(now[0], now[1])
		if out.is_zero_approx() and into.is_zero_approx():
			if at < points.size():
				result += "L" + _pair(place * to)
		else:
			result += "C%s %s %s" % [_pair(place * (Vector2(before[0], before[1]) + out)), _pair(place * (to + into)), _pair(place * to)]
	return result + ("z" if closed else "")


static func _pair(at: Vector2) -> String:
	return "%s %s" % [str(snappedf(at.x, 0.01)), str(snappedf(at.y, 0.01))]


## All paths of the pieces in one, for the light behind them.
static func whole_path(pieces: Array, place: Transform2D) -> String:
	var result := ""
	for one: Dictionary in pieces:
		if one.get("closed", true):
			for points in outlines(one):
				result += path_of(points, true, place)
	return result


## colors: paint -> "#rrggbb"
static func draw(pieces: Array, place: Transform2D, colors: Dictionary) -> String:
	var result := ""
	for one: Dictionary in pieces:
		var color: String = colors.get(one.get("paint", "metal"), "#ffffff")
		var wide: float = one.get("wide", 2.0)
		for points in outlines(one):
			var path := path_of(points, one.get("closed", true), place)
			if path == "":
				continue
			if one.get("closed", true):
				result += "<path d=\"%s\" fill=\"%s\"%s" % [path, color, " stroke=\"%s\" stroke-width=\"2.5\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>" % colors["line"] if one.get("edge", true) else "/>"]
				continue
			if one.get("edge", true):
				result += _line(path, colors["line"], wide + 3.6)
			result += _line(path, color, wide)
	return result


static func _line(path: String, color: String, wide: float) -> String:
	return "<path d=\"%s\" fill=\"none\" stroke=\"%s\" stroke-width=\"%.2f\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>" % [path, color, wide]


## The room the points need.
static func bounds(pieces: Array, place := Transform2D.IDENTITY) -> Rect2:
	var result := Rect2()
	var is_first := true
	for one: Dictionary in pieces:
		for points in outlines(one):
			for point in along(points, one.get("closed", true)):
				var at: Vector2 = place * point
				result = Rect2(at, Vector2.ZERO) if is_first else result.expand(at)
				is_first = false
	return result


static func curve_of(points: Array, closed: bool) -> Curve2D:
	var result := Curve2D.new()
	for p: Array in points + ([points[0]] if closed and points else []):
		result.add_point(Vector2(p[0], p[1]), Vector2(p[2], p[3]), Vector2(p[4], p[5]))
	return result


## Many points along the edge.
static func along(points: Array, closed: bool) -> PackedVector2Array:
	return curve_of(points, closed).tessellate(4, 6.0)


# --- Taking an SVG apart ------------------------------------------------------


## paints: "#rrggbb" -> paint. Knows paths, circles and ellipses; everything the drawer uses.
static func from_svg(svg: String, paints: Dictionary, line_color: String) -> Array:
	var result := []
	var attributes := RegEx.create_from_string("([\\w-]+)=\"([^\"]*)\"")
	var last_path := ""
	for found in RegEx.create_from_string("<(path|circle|ellipse)([^>]*)/>").search_all(svg):
		var has := {}
		for each in attributes.search_all(found.get_string(2)):
			has[each.get_string(1)] = each.get_string(2)
		var parts: Array[Array] = []
		if found.get_string(1) == "path":
			parts = _read_path(has.get("d", ""))
		else:
			var middle := Vector2(has.get("cx", "0").to_float(), has.get("cy", "0").to_float())
			var rx: float = has.get("rx", has.get("r", "0")).to_float()
			var ry: float = has.get("ry", has.get("r", "0")).to_float()
			parts = [[_round_points(middle, rx, ry), true]]
		var is_line: bool = has.get("fill", "") == "none"
		var color: String = has.get("stroke" if is_line else "fill", "#000000").to_lower()
		var mine: String = has.get("d", "") + has.get("cx", "") + has.get("cy", "")
		# A line drawn twice: first the wide dark one below it.
		if is_line and color == line_color and mine:
			last_path = mine
			if svg.count("d=\"%s\"" % has.get("d", "-")) > 1 or found.get_string(1) != "path":
				continue
		for part: Array in parts:
			if part[0].size() < 2:
				continue
			result.append({"points": part[0], "closed": part[1] and not is_line, "paint": paints.get(color, "metal"), "edge": last_path == mine if is_line else has.has("stroke"), "wide": has.get("stroke-width", "2").to_float() if is_line else 2.0, "mirror": ""})
			if is_line and part[1]:
				# A ring: the line ends where it began.
				result[-1]["points"] = part[0] + [part[0][0].duplicate()]
	return result


static func _round_points(middle: Vector2, rx: float, ry: float) -> Array:
	const K := 0.5523
	return [[middle.x, middle.y - ry, -rx * K, 0.0, rx * K, 0.0], [middle.x + rx, middle.y, 0.0, -ry * K, 0.0, ry * K],
		[middle.x, middle.y + ry, rx * K, 0.0, -rx * K, 0.0], [middle.x - rx, middle.y, 0.0, ry * K, 0.0, -ry * K]]


## [[points, closed], ...], one for every "M".
static func _read_path(data: String) -> Array[Array]:
	var result: Array[Array] = []
	var words := PackedStringArray()
	for found in RegEx.create_from_string("[MLHVCQAZmlhvcqaz]|-?(?:\\d+\\.?\\d*|\\.\\d+)").search_all(data):
		words.append(found.get_string())
	var points: Array = []
	var at := Vector2.ZERO
	var start := Vector2.ZERO
	var command := ""
	var i := 0
	while i < words.size():
		if words[i].to_lower() != words[i].to_upper():
			command = words[i]
			i += 1
			if command.to_lower() == "z":
				_close(points)
				result.append([points, true])
				points = []
				at = start
				continue
		var near := at if command == command.to_lower() else Vector2.ZERO
		var next := func(many: int) -> PackedFloat32Array:
			var numbers := PackedFloat32Array()
			for n in many:
				numbers.append(words[i + n].to_float() if i + n < words.size() else 0.0)
			return numbers
		match command.to_lower():
			"m":
				var n: PackedFloat32Array = next.call(2)
				i += 2
				if points.size() > 1:
					result.append([points, false])
				at = near + Vector2(n[0], n[1])
				start = at
				points = [_corner(at)]
				command = "l" if command == "m" else "L"
			"l", "h", "v":
				if points.is_empty():
					points = [_corner(at)]
				var many := 2 if command.to_lower() == "l" else 1
				var n: PackedFloat32Array = next.call(many)
				i += many
				match command:
					"H", "h":
						at.x = near.x + n[0]
					"V", "v":
						at.y = near.y + n[0]
					_:
						at = near + Vector2(n[0], n[1])
				points.append(_corner(at))
			"c", "q":
				if points.is_empty():
					points = [_corner(at)]
				var is_cubic := command.to_lower() == "c"
				var n: PackedFloat32Array = next.call(6 if is_cubic else 4)
				i += 6 if is_cubic else 4
				var one := near + Vector2(n[0], n[1])
				var two := near + Vector2(n[2], n[3])
				var to := near + Vector2(n[4], n[5]) if is_cubic else two
				if not is_cubic:
					two = to + (one - to) * 2.0 / 3.0
					one = at + (one - at) * 2.0 / 3.0
				_curve(points, at, one, two, to)
				at = to
			"a":
				var n: PackedFloat32Array = next.call(7)
				i += 7
				var to := near + Vector2(n[5], n[6])
				_arc(points, at, to, n[0], n[1], n[3] != 0.0, n[4] != 0.0)
				at = to
			_:
				i += 1
	if points.size() > 1:
		result.append([points, false])
	return result


static func _corner(at: Vector2) -> Array:
	return [at.x, at.y, 0.0, 0.0, 0.0, 0.0]


static func _curve(points: Array, from: Vector2, one: Vector2, two: Vector2, to: Vector2) -> void:
	points[-1][4] = one.x - from.x
	points[-1][5] = one.y - from.y
	points.append([to.x, to.y, two.x - to.x, two.y - to.y, 0.0, 0.0])


## The last point is the first one again: together they are one.
static func _close(points: Array) -> void:
	if points.size() > 2 and absf(points[0][0] - points[-1][0]) < 0.02 and absf(points[0][1] - points[-1][1]) < 0.02:
		points[0][2] = points[-1][2]
		points[0][3] = points[-1][3]
		points.pop_back()


## A piece of a circle or an ellipse that does not lean, as the SVG rules say.
static func _arc(points: Array, from: Vector2, to: Vector2, rx: float, ry: float, large: bool, sweep: bool) -> void:
	if points.is_empty():
		points.append(_corner(from))
	if rx <= 0.0 or ry <= 0.0:
		points.append(_corner(to))
		return
	var half := (from - to) / 2.0
	var fit := half.x * half.x / (rx * rx) + half.y * half.y / (ry * ry)
	if fit > 1.0:
		rx *= sqrt(fit)
		ry *= sqrt(fit)
	var below := rx * rx * half.y * half.y + ry * ry * half.x * half.x
	var much := sqrt(maxf((rx * rx * ry * ry - below) / maxf(below, 0.000001), 0.0)) * (-1.0 if large == sweep else 1.0)
	var shifted := Vector2(much * rx * half.y / ry, -much * ry * half.x / rx)
	var middle := shifted + (from + to) / 2.0
	var begin := Vector2((half.x - shifted.x) / rx, (half.y - shifted.y) / ry).angle()
	var end := Vector2((-half.x - shifted.x) / rx, (-half.y - shifted.y) / ry).angle()
	var whole := end - begin
	if sweep and whole < 0.0:
		whole += TAU
	elif not sweep and whole > 0.0:
		whole -= TAU
	var steps := maxi(ceili(absf(whole) / (PI / 2.0) - 0.001), 1)
	var each := whole / steps
	var long := 4.0 / 3.0 * tan(each / 4.0)
	var at := from
	for step in steps:
		var a := begin + each * step
		var b := a + each
		var goal := middle + Vector2(cos(b) * rx, sin(b) * ry) if step < steps - 1 else to
		_curve(points, at, at + Vector2(-sin(a) * rx, cos(a) * ry) * long, goal - Vector2(-sin(b) * rx, cos(b) * ry) * long, goal)
		at = goal
