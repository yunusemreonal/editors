@tool
extends RefCounted
## Draws the picture of a weapon out of parts: which head, how long, how wide, guard, grip, material, light around it.
## The same weapon is written twice as an SVG: upright for the hand, and slanted as the picture of the item.
## The parts are written into the file, too, so that the picture can be changed again later.

const MARK := "<!--weapon "
const FOLDER := "res://art/items/"
const OUTLINE := "#2b2130"
const EDGE := " stroke=\"#2b2130\" stroke-width=\"2.5\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>"

## Kind of weapon -> its heads.
const HEADS := {
	"Blade": ["Straight", "Leaf", "Curved", "Wavy", "Thin", "Broad", "Saw", "Broken"],
	"Axe": ["One side", "Two sides", "Bearded"],
	"Hammer": ["Block", "Spiked ball", "Round"],
	"Spear": ["Leaf", "Trident", "Halberd"],
	"Scythe": ["Long", "Short"],
	"Bow": ["Simple", "Recurve", "Crossbow"],
	"Staff": ["Crystal", "Orb", "Ring", "Star", "Moon"],
}
const GUARDS := ["None", "Bar", "Curved", "Wings", "Disc"]
const POMMELS := ["None", "Ball", "Gem", "Ring"]
const MARKS := ["None", "Groove", "Edge", "Runes", "Cracks"]
const LIGHTS := ["None", "Glow", "Flames", "Frost", "Sparks", "Drops"]
## Material -> color of the head, color of the guard.
const MATERIALS := {
	"Wood": ["#c08e5c", "#8a5a33"],
	"Bone": ["#ece2c8", "#b8a883"],
	"Rust": ["#b57d57", "#7d5a48"],
	"Bronze": ["#d69a55", "#96623a"],
	"Iron": ["#b9c0cc", "#7f8798"],
	"Steel": ["#dde3ee", "#8b93a6"],
	"Silver": ["#f1f5fb", "#a9b4c8"],
	"Gold": ["#f5d566", "#b98a2c"],
	"Obsidian": ["#5b5476", "#393250"],
	"Crystal": ["#a8ebf7", "#5fa8d0"],
	"Blood": ["#d65358", "#7a2b38"],
}
const START := {
	"family": "Blade", "head": "Straight", "long": 0.8, "wide": 1.0, "guard": "Bar", "pommel": "Ball",
	"mark": "Groove", "light": "None", "material": "Steel", "metal": "#dde3ee", "trim": "#8b93a6", "grip": "#6b4226", "glow": "#ff8a3c",
}
## Which of the settings a kind of weapon has besides head, length and width.
const HAS_GUARD := ["Blade"]
const HAS_POMMEL := ["Blade", "Axe", "Hammer", "Scythe"]
const HAS_MARK := ["Blade", "Axe", "Hammer"]


static func whole(look: Dictionary) -> Dictionary:
	var result := START.merged(look, true)
	if not HEADS.has(result["family"]):
		result["family"] = "Blade"
	if not HEADS[result["family"]].has(result["head"]):
		result["head"] = HEADS[result["family"]][0]
	return result


# --- The two pictures ---------------------------------------------------------


## Standing upright, as it is held in the hand.
static func held(look: Dictionary) -> String:
	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"48\" height=\"144\" viewBox=\"0 0 24 72\">%s%s</svg>" % [_note(look), body(look)]


## Slanted, as large as fits.
static func icon(look: Dictionary) -> String:
	var all := whole(look)
	var top := top_of(all) - 1.0
	var low := low_of(all)
	var big := clampf(66.0 / (low - top), 0.9, 1.6)
	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"128\" height=\"128\" viewBox=\"0 0 64 64\">%s<g transform=\"translate(32 32) rotate(45) scale(%.3f) translate(-12 %.2f)\">%s</g></svg>" % [_note(look), big, -(top + low) / 2.0, body(look, 1.7)]


static func _note(look: Dictionary) -> String:
	return MARK + JSON.stringify(whole(look)) + "-->"


## The parts a picture was drawn with; {} if it was not drawn here.
static func read(file: String) -> Dictionary:
	if file.get_extension() != "svg" or not FileAccess.file_exists(file):
		return {}
	var text := FileAccess.get_file_as_string(file)
	var from := text.find(MARK)
	if from < 0:
		return {}
	from += MARK.length()
	var data: Variant = JSON.parse_string(text.substr(from, text.find("-->", from) - from))
	return whole(data) if data is Dictionary else {}


## Only a piece of the picture in the hand, larger: for choosing a guard or a grip.
static func piece(look: Dictionary, from: float, high: float) -> String:
	return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"64\" viewBox=\"0 %.1f 24 %.1f\">%s</svg>" % [roundi(64.0 * 24.0 / high), from, high, body(look)]


## A picture to look at before anything is saved.
static func texture(svg: String, scale := 1.0) -> Texture2D:
	var image := Image.new()
	if image.load_svg_from_string(svg, scale) != OK:
		return null
	return ImageTexture.create_from_image(image)


## Writes both pictures: [icon, held]. A picture that was not drawn here is never overwritten.
static func save(look: Dictionary, title: String) -> PackedStringArray:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var base := title
	var number := 2
	while not (_is_free(FOLDER + base + ".svg") and _is_free(FOLDER + base + "_held.svg")):
		base = "%s_%d" % [title, number]
		number += 1
	return write(look, FOLDER + base + ".svg", FOLDER + base + "_held.svg")


static func write(look: Dictionary, icon_file: String, held_file: String) -> PackedStringArray:
	var files := {icon_file: icon(look), held_file: held(look)}
	for path: String in files:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return PackedStringArray()
		file.store_string(files[path])
		file.close()
	return PackedStringArray(files.keys())


static func _is_free(path: String) -> bool:
	return not FileAccess.file_exists(path)


# --- Parts --------------------------------------------------------------------


static func _color(from: Variant) -> String:
	return "#" + (from if from is Color else Color(str(from))).to_html(false)


static func _dark(from: Variant, much := 0.28) -> String:
	return "#" + Color(str(from)).lerp(Color("#1a1420"), much).to_html(false)


static func _bright(from: Variant, much := 0.5) -> String:
	return "#" + Color(str(from)).lerp(Color.WHITE, much).to_html(false)


static func _part(path: String, fill: String) -> String:
	return "<path d=\"%s\" fill=\"%s\"%s" % [path, fill, EDGE]


static func _line(path: String, color: String, wide: float) -> String:
	return "<path d=\"%s\" fill=\"none\" stroke=\"%s\" stroke-width=\"%.2f\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>" % [path, color, wide]


## A line with a dark edge.
static func _rod(path: String, color: String, wide: float) -> String:
	return _line(path, OUTLINE, wide + 3.6) + _line(path, color, wide)


static func _ball(x: float, y: float, r: float, fill: String) -> String:
	return "<circle cx=\"%.2f\" cy=\"%.2f\" r=\"%.2f\" fill=\"%s\"%s" % [x, y, r, fill, EDGE]


## Numbers in a path: "M{0} {1}L..." with everything rounded.
static func _path(form: String, numbers: Array) -> String:
	return form.format(numbers.map(func(one: float) -> String: return str(snappedf(one, 0.01))))


## Y of the tip.
static func top_of(all: Dictionary) -> float:
	return 3.0 + (1.0 - clampf(all["long"], 0.2, 1.0)) * 34.0


## Y of the lowest point.
static func low_of(all: Dictionary) -> float:
	if all["family"] == "Bow" and all["head"] != "Crossbow":
		return top_of(all) + (39.0 if all["head"] == "Recurve" else 42.0)
	return 68.0 if all["family"] == "Bow" else 71.0


## room: the picture in the hand is narrow; the slanted one has more room for what is wide.
static func body(look: Dictionary, room := 1.0) -> String:
	var all := whole(look)
	match all["family"]:
		"Axe":
			return _axe(all)
		"Hammer":
			return _hammer(all)
		"Spear":
			return _spear(all)
		"Scythe":
			return _scythe(all, room)
		"Bow":
			return _bow(all, room)
		"Staff":
			return _staff(all)
	return _blade(all)


static func _pommel(all: Dictionary, y := 66.0) -> String:
	match all["pommel"]:
		"Ball":
			return _ball(12, y, 3.5, _color(all["trim"]))
		"Gem":
			return _part("M12 %.1fl4 4-4 4-4-4z" % (y - 4.5), _color(all["glow"]))
		"Ring":
			return "<circle cx=\"12\" cy=\"%.1f\" r=\"2.8\" fill=\"none\" stroke=\"%s\" stroke-width=\"5\"/><circle cx=\"12\" cy=\"%.1f\" r=\"2.8\" fill=\"none\" stroke=\"%s\" stroke-width=\"2\"/>" % [y, OUTLINE, y, _color(all["trim"])]
	return ""


## The long stick of axes, spears and so on.
static func _stick(all: Dictionary, from: float, to := 69.0, wide := 3.4) -> String:
	var result := _rod("M12 %.1fV%.1f" % [from, to - 1.5], _color(all["grip"]), wide)
	for y: float in [50.0, 54.0, 58.0]:
		result += _line("M10.6 %.1fl2.8 -1.6" % y, _dark(all["grip"], 0.35), 1.2)
	return result


# --- Swords and daggers -------------------------------------------------------


static func _blade(all: Dictionary) -> String:
	var top := top_of(all)
	var low := 47.0
	var h := low - top
	var w: float = 5.0 * clampf(all["wide"], 0.4, 1.7)
	var metal := _color(all["metal"])
	var path := ""
	match all["head"]:
		"Leaf":
			path = _path("M12 {0}C{1} {2} {3} {4} {5} {6}H{7}C{8} {4} {9} {2} 12 {0}z", [top, 12 + w * 1.7, top + h * 0.35, 12 + w * 0.5, top + h * 0.7, 12 + w * 0.75, low, 12 - w * 0.75, 12 - w * 0.5, 12 - w * 1.7])
		"Curved":
			path = _path("M{0} {1}C{2} {3} {4} {5} {6} {7}H{8}C{9} {5} {10} {3} {0} {1}z", [12 - w * 0.9, top, 12 + w * 1.5, top + h * 0.25, 12 + w * 1.2, top + h * 0.7, 12 + w * 0.7, low, 12 - w * 0.7, 12 - w * 0.1, 12 + w * 0.3])
		"Wavy":
			path = "M12 %.2f" % top
			var step := (h - 4.0) / 4.0
			for i in 4:
				path += _path("Q{0} {1} {2} {3}", [12 + w * (1.7 if i % 2 == 0 else 0.5), top + 4 + step * (i + 0.4) - 2, 12 + w * (0.75 if i < 3 else 0.8), top + 4 + step * (i + 1)])
			path += _path("H{0}", [12 - w * 0.8])
			for i in range(3, -1, -1):
				path += _path("Q{0} {1} {2} {3}", [12 - w * (0.5 if i % 2 == 0 else 1.7), top + 4 + step * (i + 0.6) - 2, 12 - w * (0.75 if i else 0.0), top + 4 + step * i if i else top])
			path += "z"
		"Thin":
			path = _path("M12 {0}L{1} {2}V{3}H{4}V{2}z", [top, 12 + w * 0.5, top + 10, low, 12 - w * 0.5])
		"Broad":
			path = _path("M{0} {1}L{2} {3}Q{4} {5} {6} {7}H{0}z", [12 - w * 0.9, top + 3, 12 + w * 1.1, top, 12 + w * 2.0, top + h * 0.55, 12 + w * 0.7, low])
		"Saw":
			path = _path("M12 {0}L{1} {2}", [top, 12 + w * 0.9, top + 7])
			var teeth := maxi(roundi((h - 9.0) / 6.0), 2)
			var tall := (h - 9.0) / teeth
			for i in teeth:
				path += _path("L{0} {1}L{2} {3}", [12 + w * 1.5, top + 7 + tall * (i + 0.75), 12 + w * 0.75, top + 7 + tall * (i + 1)])
			path += _path("V{0}H{1}V{2}z", [low, 12 - w * 0.9, top + 7])
		"Broken":
			path = _path("M{0} {1}L{2} {3}L{4} {5}L{6} {7}V{8}H{0}z", [12 - w, top + h * 0.12, 12 - w * 0.2, top + h * 0.3, 12 + w * 0.2, top + h * 0.2, 12 + w, top + h * 0.42, low])
		_:
			path = _path("M12 {0}L{1} {2}V{3}H{4}V{2}z", [top, 12 + w, top + minf(8.0 + w * 0.3, h * 0.5), low, 12 - w])
	var result := _light(all, path, top, low, w)
	result += _part(path, metal)
	result += _mark(all, top + minf(9.0, h * 0.35), low - 3.0, 12.0 + (w * 0.15 if all["head"] == "Curved" else 0.0), w)
	result += _rod("M12 53V%s" % ("63" if all["pommel"] != "None" else "66"), _color(all["grip"]), 3.4)
	for y: float in [55.5, 59.5]:
		result += _line("M10.4 %.1fl3.2 -1.8" % y, _dark(all["grip"], 0.35), 1.2)
	result += _pommel(all)
	var trim := _color(all["trim"])
	match all["guard"]:
		"Bar":
			result += _part("M3 46h18v5H3z", trim)
		"Curved":
			result += _part("M1.800 42Q5 47.500 12 47.500 19 47.500 22.200 42 23 52 12 52 1 52 1.800 42z", trim)
		"Wings":
			result += _part("M12 46L22.500 41 20 47.500 21.500 51.500 12 52.500 2.500 51.500 4 47.500 1.500 41z", trim)
			result += "<circle cx=\"12\" cy=\"49\" r=\"1.8\" fill=\"%s\"/>" % _color(all["glow"])
		"Disc":
			result += "<ellipse cx=\"12\" cy=\"48.500\" rx=\"7.500\" ry=\"3\" fill=\"%s\"%s" % [trim, EDGE]
		_:
			result += _part("M8.500 47h7v3.500h-7z", trim)
	return result


## Something on the head: a groove, letters that shine...
static func _mark(all: Dictionary, from: float, to: float, x: float, w: float) -> String:
	if to - from < 4.0:
		return ""
	match all["mark"]:
		"Groove":
			return _line("M%.2f %.2fV%.2f" % [x, from + 1, to], _dark(all["metal"]), 2.0)
		"Edge":
			return _line("M%.2f %.2fV%.2f" % [x - w * 0.45, from + 1, to], _bright(all["metal"], 0.75), maxf(w * 0.35, 1.2))
		"Runes":
			var result := ""
			var y := from + 2.0
			var number := 0
			while y < to - 2.0:
				result += _line("M%.2f %.2f%s" % [x, y, ["l-1.500 2 3 1.500", "v3.500M%.2f %.2fh2.500" % [x - 1.2, y + 1.7], "l1.500 1.700-1.500 1.700-1.500-1.700z"][number % 3]], _color(all["glow"]), 1.4)
				y += 6.5
				number += 1
			return result
		"Cracks":
			var path := "M%.2f %.2f" % [x, from]
			var y := from
			var side := 1.0
			while y < to - 4.0:
				y += 4.0
				path += "L%.2f %.2f" % [x + side * w * 0.4, y]
				side = -side
			return _line(path, _color(all["glow"]), 1.5)
	return ""


# --- Light around it ----------------------------------------------------------


## Drawn behind the head. path: its outline.
static func _light(all: Dictionary, path: String, top: float, low: float, w: float) -> String:
	var glow := _color(all["glow"])
	var result := ""
	if all["light"] != "None":
		result += "<path d=\"%s\" fill=\"%s\" stroke=\"%s\" stroke-width=\"8\" stroke-linejoin=\"round\" opacity=\"0.35\"/>" % [path, glow, glow]
	# On both sides of the head, not in the middle of it.
	var h := low - top
	var out := minf(w + 3.0, 9.0)
	var places := [[12 - out, top + h * 0.3, 1.0], [12 + out, top + h * 0.15, 0.8], [12 + out, top + h * 0.55, 1.0], [12 - out, top + h * 0.72, 0.8]]
	for one: Array in places:
		var x: float = one[0]
		var y: float = one[1]
		var s: float = one[2]
		match all["light"]:
			"Flames":
				result += "<path d=\"%s\" fill=\"%s\"/>" % [_path("M{0} {1}Q{2} {3} {4} {5}Q{0} {6} {7} {5}Q{7} {3} {0} {1}z", [x, y - 6 * s, x + 3.4 * s, y - 1 * s, x + 2.6 * s, y + 2.5 * s, y + 6.0 * s, x - 2.6 * s]), glow]
				result += "<circle cx=\"%.2f\" cy=\"%.2f\" r=\"%.2f\" fill=\"%s\"/>" % [x, y + 2 * s, 1.4 * s, _bright(all["glow"], 0.65)]
			"Frost":
				result += _line(_path("M{0} {1}V{2}M{3} {4}L{5} {6}M{3} {6}L{5} {4}", [x, y - 3 * s, y + 3 * s, x - 2.5 * s, y - 1.6 * s, x + 2.5 * s, y + 1.6 * s]), _bright(all["glow"], 0.45), 1.2)
			"Sparks":
				result += _line(_path("M{0} {1}L{2} {3}L{4} {3}L{5} {6}", [x + 1 * s, y - 4 * s, x - 1.4 * s, y, x + 1.4 * s, x - 1 * s, y + 4 * s]), _bright(all["glow"], 0.25), 1.6)
			"Drops":
				result += "<path d=\"%s\" fill=\"%s\"/>" % [_path("M{0} {1}Q{2} {3} {0} {4}Q{5} {3} {0} {1}z", [x, y - 3.5 * s, x + 3.6 * s, y + 2.5 * s, y + 3.4 * s, x - 3.6 * s]), glow]
	return result


# --- Everything on a stick ----------------------------------------------------


static func _axe(all: Dictionary) -> String:
	var top := top_of(all)
	var w: float = clampf(all["wide"], 0.4, 1.35)
	var metal := _color(all["metal"])
	var out := minf(8.6 * w, 10.6)
	var side := func(way: float, low: float) -> String:
		return _path("M{0} {1}L{2} {3}Q{4} {5} {2} {6}L{0} {7}z", [12 + way * 1.5, top + 9, 12 + way * out * 0.85, top + 3, 12 + way * out * 1.16, top + 14, top + low, top + 19])
	var edge := func(way: float, low: float) -> String:
		return _line(_path("M{0} {1}Q{2} {3} {4} {5}", [12 + way * out * 0.78, top + 6, 12 + way * out * 0.96, top + 14, 12 + way * out * 0.78, top + low - 3]), _bright(all["metal"], 0.7), 1.5)
	var right: String = side.call(1.0, 34.0 if all["head"] == "Bearded" else 26.0)
	var left: String = side.call(-1.0, 26.0) if all["head"] == "Two sides" else _path("M10.5 {0}L{1} {2}L10.5 {3}z", [top + 11, 12 - out * 0.6, top + 14, top + 17])
	var result := _light(all, right + left, top, top + 28.0, out * 0.7)
	result += _stick(all, top + 3.0) + _part(right, metal) + _part(left, metal)
	match all["mark"]:
		"Edge", "Groove":
			result += edge.call(1.0, 34.0 if all["head"] == "Bearded" else 26.0)
			if all["head"] == "Two sides":
				result += edge.call(-1.0, 26.0)
		"Runes", "Cracks":
			result += _mark(all, top + 9.0, top + 22.0, 12.0 + out * 0.45, 3.0)
	result += _part("M9 %.1fh6v7H9z" % (top + 10.5), _color(all["trim"]))
	return result + _pommel(all, 67.0)


static func _hammer(all: Dictionary) -> String:
	var top := top_of(all)
	var w: float = clampf(all["wide"], 0.4, 1.15)
	var metal := _color(all["metal"])
	var trim := _color(all["trim"])
	var out := 9.6 * w
	var result := ""
	var path := ""
	match all["head"]:
		"Spiked ball":
			var middle := top + 11.0
			for i in 8:
				var way := Vector2.from_angle(TAU * i / 8.0 - PI / 2.0)
				var wing := way.orthogonal() * 2.6 * w
				var tip := Vector2(12, middle) + way * out * 1.12
				var foot := Vector2(12, middle) + way * out * 0.6
				path += _path("M{0} {1}L{2} {3}L{4} {5}z", [tip.x, tip.y, foot.x + wing.x, foot.y + wing.y, foot.x - wing.x, foot.y - wing.y])
			result = _light(all, path, top, top + 22.0, out * 0.7) + _stick(all, middle) + _part(path, trim)
			result += _ball(12, middle, out * 0.72, metal)
		"Round":
			path = _path("M{0} {1}H{2}Q{3} {4} {2} {5}H{0}Q{6} {4} {0} {1}z", [12 - out * 0.75, top + 2, 12 + out * 0.75, 12 + out * 1.2, top + 10, top + 18, 12 - out * 1.2])
			result = _light(all, path, top, top + 20.0, out * 0.7) + _stick(all, top + 6.0) + _part(path, metal)
			result += _line(_path("M{0} {1}V{2}M{3} {1}V{2}", [12 - out * 0.55, top + 4, top + 16, 12 + out * 0.55]), trim, 2.4)
		_:
			path = _path("M{0} {1}H{2}V{3}H{0}z", [12 - out, top + 2, 12 + out, top + 19])
			result = _light(all, path, top, top + 20.0, out * 0.7) + _stick(all, top + 6.0) + _part(path, metal)
			result += "<path d=\"%s\" fill=\"%s\"/>" % [_path("M{0} {1}h2.6v14.5h-2.6zM{2} {1}h2.6v14.5h-2.6z", [12 - out + 1.4, top + 3.25, 12 + out - 4.0]), trim]
	if all["mark"] in ["Runes", "Cracks"]:
		result += _mark(all, top + 3.0, top + 18.0, 12.0, 4.0)
	else:
		result += _line(_path("M{0} {1}H{2}", [12 - out * 0.4, top + 5.5, 12 + out * 0.4]), _bright(all["metal"], 0.7), 1.6)
	result += _part("M9.500 %.1fh5v4h-5z" % (top + 20.0), trim)
	return result + _pommel(all, 67.0)


static func _spear(all: Dictionary) -> String:
	var top := top_of(all)
	var w: float = clampf(all["wide"], 0.4, 1.4)
	var metal := _color(all["metal"])
	var result := ""
	match all["head"]:
		"Trident":
			var out := 7.4 * w
			var path := _path("M12 {0}l2.2 5v10h{1}V{2}l2 -5 1.4 5V{3}H{4}V{2}l1.4 -5 2 5V{5}h{1}V{6}z", [top, out - 4.2, top + 9, top + 20, 12 - out - 1.2, top + 15, top + 5])
			path = _path("M12 {0}L14.4 {1}V{2}H{3}V{4}L{5} {6}L{7} {4}V{8}H{9}V{4}L{10} {6}L{11} {4}V{2}H9.6V{1}z", [top, top + 6, top + 15, 12 + out - 2.4, top + 8, 12 + out - 0.4, top + 2.5, 12 + out + 1.4, top + 20, 12 - out - 1.4, 12 - out + 0.4, 12 - out + 2.4])
			result = _light(all, path, top, top + 22.0, out * 0.8) + _stick(all, top + 18.0) + _part(path, metal)
		"Halberd":
			var blade := _path("M12 {0}L{1} {2}L12 {3}L{4} {2}z", [top, 12 + 3.6 * w, top + 9, top + 18, 12 - 3.6 * w])
			var wing := _path("M12.5 {0}L{1} {2}Q{3} {4} {1} {5}L12.5 {6}z", [top + 17, 12 + 8 * w, top + 12, 12 + 11.4 * w, top + 22, top + 32, top + 27])
			var hook := _path("M11.5 {0}L{1} {2}L11.5 {3}z", [top + 18, 12 - 7.5 * w, top + 20, top + 24])
			result = _light(all, blade + wing, top, top + 32.0, 6.0 * w) + _stick(all, top + 14.0) + _part(wing, metal) + _part(hook, metal) + _part(blade, metal)
		_:
			var path := _path("M12 {0}L{1} {2}L12 {3}L{4} {2}z", [top, 12 + 6 * w, top + 13, top + 26, 12 - 6 * w])
			result = _light(all, path, top, top + 26.0, 5.0 * w) + _stick(all, top + 20.0) + _part(path, metal)
			result += _line("M12 %.1fV%.1f" % [top + 7, top + 19], _dark(all["metal"]) if all["mark"] != "Runes" else _color(all["glow"]), 1.8)
	return result + _part("M8.500 %.1fh7v4h-7z" % (top + (30.0 if all["head"] == "Halberd" else 21.0 if all["head"] == "Trident" else 25.0)), _color(all["trim"]))


static func _scythe(all: Dictionary, room: float) -> String:
	var top := top_of(all)
	var w: float = clampf(all["wide"], 0.4, 1.4)
	var low := top + (30.0 if all["head"] == "Long" else 21.0) * lerpf(1.0, room, 0.3)
	var far := 12.0 - 10.2 * room
	var thick := 5.0 * w
	var path := _path("M15 {0}Q{1} {2} {3} {4}Q{5} {6} 14 {7}z", [top + 1, far + 3.0, top - 1, far, low, far + 3.0 + thick * 0.4, top + 7 + thick, top + 8 + thick])
	var result := _light(all, path, top, low, 6.0) + _stick(all, top + 3.0)
	result += _part(path, _color(all["metal"]))
	result += _line(_path("M{0} {1}Q{2} {3} 11 {4}", [far + 1.6, low - 6, far + 4.5, top + 6 + thick * 0.7, top + 5 + thick * 0.75]), _bright(all["metal"], 0.7), 1.3)
	result += _part("M9 %.1fh6v6H9z" % (top + 4.0), _color(all["trim"]))
	return result + _pommel(all, 67.0)


static func _bow(all: Dictionary, room: float) -> String:
	var top := top_of(all)
	var wide: float = 2.6 * clampf(all["wide"], 0.6, 1.5)
	var wood := _color(all["grip"])
	var limbs := ""
	var out := 9.6 * lerpf(1.0, room, 0.6)
	# Its two ends.
	var left := 12.0 - out
	var right := 12.0 + out
	var tie := top + 27.0
	match all["head"]:
		"Recurve":
			limbs = _path("M{4} {0}Q{5} {1} {6} {2}Q12 {3} {7} {2}Q{8} {1} {9} {0}", [top + 22, top + 28, top + 25, top - 6, left, left + 0.6, left + 3.0, right - 3.0, right - 0.6, right])
			tie = top + 24.0
		"Crossbow":
			limbs = _path("M{2} {0}Q12 {1} {3} {0}", [top + 18, top + 2, left, right])
			tie = top + 18.0
		_:
			limbs = _path("M{2} {0}Q12 {1} {3} {0}", [top + 27, top - 5, left, right])
	var pulled := tie + (8.0 if all["head"] == "Crossbow" else 14.0)
	var result := _light(all, limbs, top + 4.0, top + 26.0, 5.0)
	if all["head"] == "Crossbow":
		result += _rod("M12 %.1fV64" % (top + 9.0), wood, 5.0) + _line("M12 %.1fV60" % (top + 12.0), _dark(all["grip"]), 1.6)
	result += _line(_path("M{2} {0}L12 {1}L{3} {0}", [tie, pulled, left, right]), "#efe9f7", 1.4)
	result += _rod(limbs, _color(all["metal"]) if all["head"] == "Crossbow" else wood, wide)
	result += _rod("M12 %.1fV%.1f" % [top + 7.0, pulled], "#d9b27a", 1.4)
	result += _part(_path("M12 {0}L16 {1}H8z", [top, top + 8]), _color(all["metal"]) if all["light"] == "None" else _color(all["glow"]))
	if all["head"] != "Crossbow":
		result += _part("M9.500 %.1fh5v5h-5z" % (top + (10.0 if all["head"] == "Simple" else 9.0)), _color(all["trim"]))
	return result


static func _staff(all: Dictionary) -> String:
	var top := top_of(all)
	var w: float = clampf(all["wide"], 0.5, 1.4)
	var glow := _color(all["glow"])
	var trim := _color(all["trim"])
	var middle := top + 11.0
	var r := 7.4 * w
	var head := ""
	var path := ""
	match all["head"]:
		"Orb":
			path = _path("M{0} {1}a{2} {2} 0 1 0 {3} 0a{2} {2} 0 1 0 -{3} 0z", [12 - r * 0.85, middle, r * 0.85, r * 1.7])
			head = _part(path, glow) + "<circle cx=\"%.2f\" cy=\"%.2f\" r=\"%.2f\" fill=\"%s\"/>" % [12 - r * 0.28, middle - r * 0.3, r * 0.24, _bright(all["glow"], 0.8)]
			head += _rod(_path("M{0} {1}Q{2} {3} 12 {4}Q{5} {3} {6} {1}", [12 - r * 1.1, middle, 12 - r * 1.1, middle + r * 0.9, middle + r * 1.25, 12 + r * 1.1, 12 + r * 1.1]), trim, 1.8)
		"Ring":
			path = _path("M{0} {1}a{2} {2} 0 1 0 {3} 0a{2} {2} 0 1 0 -{3} 0z", [12 - r, middle, r, r * 2.0])
			head = _rod(path, trim, 2.4) + _part(_path("M12 {0}L{1} {2}L12 {3}L{4} {2}z", [middle - r * 0.5, 12 + r * 0.42, middle, middle + r * 0.5, 12 - r * 0.42]), glow)
		"Star":
			for i in 10:
				var at := Vector2(12, middle) + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * (r * 1.15 if i % 2 == 0 else r * 0.52)
				path += ("L" if i else "M") + "%.2f %.2f" % [at.x, at.y]
			path += "z"
			head = _part(path, glow)
		"Moon":
			path = _path("M{0} {1}A{2} {2} 0 1 0 {0} {3}A{4} {4} 0 0 1 {0} {1}z", [12 + r * 0.6, middle - r * 0.85, r, middle + r * 0.85, r * 0.9])
			head = _part(path, _color(all["metal"])) + _ball(12 + r * 0.6, middle, r * 0.28, glow)
		_:
			path = _path("M12 {0}L{1} {2}L12 {3}L{4} {2}z", [middle - r * 1.35, 12 + r * 0.95, middle, middle + r * 1.35, 12 - r * 0.95])
			head = _part(path, glow) + _line(_path("M12 {0}L{1} {2}", [middle - r * 0.75, 12 - r * 0.42, middle - r * 0.05]), _bright(all["glow"], 0.85), 1.8)
	var result := _light(all, path, top, top + 22.0, r * 0.8)
	result += _stick(all, middle + r * 0.9)
	result += _part("M6.500 %.1fh11v4h-11z" % (middle + r * 1.3), trim)
	return result + head
