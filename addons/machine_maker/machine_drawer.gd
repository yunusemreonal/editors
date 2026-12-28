@tool
## Draws pictures of machines from parts. The parts are written inside the SVG file, so a picture can be changed later.

const MARK := "<!--machine "
const FOLDER := "res://ui/pictures/"
const EDGE := " stroke='#2b2118' stroke-width='3' stroke-linejoin='round' stroke-linecap='round'"

const BODIES := {
	"box": "Box", "tall": "Tower", "bench": "Bench", "furnace": "Furnace", "tank": "Tank", "press": "Press", "mill": "Mill",
}
const TOPS := {"none": "Nothing", "chimney": "Chimney", "chimneys": "Two chimneys", "funnel": "Funnel", "roof": "Roof", "lamp": "Lamp", "crane": "Crane"}
const FRONTS := {
	"none": "Nothing", "gear": "Gear", "fire": "Fire", "window": "Window", "gauge": "Gauge", "saw": "Saw", "hammer": "Hammer",
	"drop": "Drop", "bolt": "Lightning", "belt": "Belt",
}
const START := {"body": "box", "top": "none", "front": "gear", "color": "#7a6a52", "second": "#b08a4a", "front_color": "#d9b44a"}


static func whole(look: Dictionary) -> Dictionary:
	var all := START.duplicate()
	all.merge(look, true)
	return all


static func svg(look: Dictionary) -> String:
	var all := whole(look)
	var main := Color(all["color"])
	var second := Color(all["second"])
	return "<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64' viewBox='0 0 64 64'>%s%s-->%s%s%s</svg>" % [
		MARK, JSON.stringify(all), _top(all["top"], all["body"], second), _body(all["body"], main, second), _front(all["front"], Color(all["front_color"]))]


## The parts of a picture made here; empty for others.
static func read(file: String) -> Dictionary:
	if file.get_extension() != "svg" or not FileAccess.file_exists(file):
		return {}
	var text := FileAccess.get_file_as_string(file)
	var from := text.find(MARK)
	if from < 0:
		return {}
	var kept: Variant = JSON.parse_string(text.substr(from + MARK.length(), text.find("-->", from) - from - MARK.length()))
	return whole(kept) if kept is Dictionary else {}


static func texture(look: Dictionary, pixels := 128) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string(svg(look), pixels / 64.0)
	return ImageTexture.create_from_image(image)


## Writes a new file, or over the old one if it was made here.
static func write(look: Dictionary, title: String, old := "") -> String:
	var path := old
	if read(old).is_empty():
		DirAccess.make_dir_recursive_absolute(FOLDER)
		var number := 1
		path = "%smachine_%s.svg" % [FOLDER, title]
		while FileAccess.file_exists(path):
			number += 1
			path = "%smachine_%s_%d.svg" % [FOLDER, title, number]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(svg(look))
	file.close()
	return path


static func by_chance() -> Dictionary:
	var main := Color.from_hsv(randf(), randf_range(0.1, 0.45), randf_range(0.4, 0.65))
	return {"body": BODIES.keys().pick_random(), "top": TOPS.keys().pick_random(), "front": FRONTS.keys().pick_random(),
		"color": "#" + main.to_html(false), "second": "#" + Color.from_hsv(randf(), 0.35, 0.6).to_html(false),
		"front_color": "#" + Color.from_hsv(randf(), 0.6, 0.85).to_html(false)}


static func _part(path: String, color: Color) -> String:
	return "<path d='%s' fill='#%s'%s/>" % [path, color.to_html(false), EDGE]


static func _plain(path: String, color: Color) -> String:
	return "<path d='%s' fill='#%s'/>" % [path, color.to_html(false)]


static func _line(path: String, color: Color, wide: float) -> String:
	return "<path d='%s' fill='none' stroke='#%s' stroke-width='%.1f' stroke-linecap='round'/>" % [path, color.to_html(false), wide]


static func _body(kind: String, main: Color, second: Color) -> String:
	var light := main.lightened(0.22)
	var dark := main.darkened(0.25)
	match kind:
		"tall":
			return _part("M16 16h32v42H16z", main) + _plain("M18 18h7v38h-7z", light) + _plain("M41 18h5v38h-5z", dark) + _part("M12 54h40v6H12z", second)
		"bench":
			return _part("M10 40h6v20h-6zM48 40h6v20h-6z", dark) + _part("M5 32h54v10H5z", main) + _plain("M7 34h50v3H7z", light) + _part("M14 22h36v10H14z", second)
		"furnace":
			return _part("M8 60V30q0-14 24-14t24 14v30z", main) + _plain("M12 57V31q0-9 11-11-4 5-4 11v26z", light) + _part("M5 56h54v5H5z", second)
		"tank":
			return _part("M10 24q0-8 22-8t22 8v28q0 8-22 8t-22-8z", main) + _plain("M14 26q2 2 6 3v26q-4-1-6-3z", light) + _line("M10 38q0 7 22 7t22-7", dark, 3.0)
		"press":
			return _part("M8 12h48v10H8z", main) + _part("M10 22h7v30h-7zM47 22h7v30h-7z", dark) + _part("M6 50h52v10H6z", main) + _plain("M10 14h44v3H10z", light) + _part("M22 22h20v8H22z", second)
		"mill":
			return _part("M20 60l5-40h14l5 40z", main) + _plain("M23 58l4-36h4l-2 36z", light) + _part("M19 20h26l-13-10z", second)
	return _part("M7 22h50v36H7z", main) + _plain("M10 25h44v5H10z", light) + _plain("M48 31h6v24h-6z", dark) + _part("M4 54h56v6H4z", second)


static func _top(kind: String, body: String, color: Color) -> String:
	# How high the body reaches.
	var y: float = {"bench": 24.0, "press": 13.0, "mill": 12.0}.get(body, 20.0)
	match kind:
		"chimney":
			return _part("M40 %.0fV4h9v%.0fz" % [y, y - 4], color) + _line("M44 3q-4-2 0-4", Color.WHITE, 1.5)
		"chimneys":
			return _part("M14 %.0fV7h8v%.0fzM42 %.0fV3h8v%.0fz" % [y, y - 7, y, y - 3], color)
		"funnel":
			return _part("M16 4h32l-9 12v%.0fh-14v-%.0fz" % [y - 14, y - 14], color)
		"roof":
			return _part("M2 %.0fL32 3l30 %.0fz" % [y + 3, y], color)
		"lamp":
			return _part("M27 %.0fv-6q0-8 5-8t5 8v6z" % (y + 1), color.lightened(0.3))
		"crane":
			return _line("M14 %.0fV5h36v9" % (y + 2), Color("#2b2118"), 7.0) + _line("M14 %.0fV5h36v8" % (y + 2), color, 3.5)
	return ""


static func _front(kind: String, color: Color) -> String:
	var dark := Color("#2b2118")
	match kind:
		"gear":
			var teeth := ""
			for i in 8:
				var way := Vector2.from_angle(TAU * i / 8.0)
				teeth += "M%.1f %.1fL%.1f %.1f" % [32 + way.x * 8, 42 + way.y * 8, 32 + way.x * 12.5, 42 + way.y * 12.5]
			return _line(teeth, dark, 8.0) + _line(teeth, color, 4.0) + "<circle cx='32' cy='42' r='8.5' fill='#%s'%s/><circle cx='32' cy='42' r='3' fill='#2b2118'/>" % [color.to_html(false), EDGE]
		"fire":
			return _part("M20 54V42q0-9 12-9t12 9v12z", dark) + _plain("M24 53q-2-8 5-15 0 5 4 6 2-3 1-7 8 6 6 16z", Color("#f08a34")) + _plain("M28 53q0-5 4-8 5 4 4 8z", color)
		"window":
			return _part("M20 32h24v18H20z", color) + _line("M32 32v18M20 41h24", dark, 2.5)
		"gauge":
			return "<circle cx='32' cy='41' r='11' fill='#%s'%s/>" % [color.lightened(0.4).to_html(false), EDGE] + _line("M32 41l6-6", Color("#c0392b"), 3.0) + _line("M25 45a8 8 0 0 1 14 0", dark, 1.5)
		"saw":
			var teeth := ""
			for i in 24:
				var at := Vector2(32, 42) + Vector2.from_angle(TAU * i / 24.0) * (14.0 if i % 2 else 10.5)
				teeth += ("L" if i else "M") + "%.1f %.1f" % [at.x, at.y]
			return _part(teeth + "z", color) + "<circle cx='32' cy='42' r='3' fill='#2b2118'/>"
		"hammer":
			return _part("M29 34h6v20h-6z", Color("#8a6238")) + _part("M20 28h24v10H20z", color)
		"drop":
			return _part("M32 28q11 13 11 19a11 9 0 0 1-22 0q0-6 11-19z", color) + _line("M27 47q1 4 4 4", color.lightened(0.5), 2.5)
		"bolt":
			return _part("M36 27L22 45h9l-3 12 15-18h-9z", color)
		"belt":
			return _part("M12 40h40q5 0 5 5t-5 5H12q-5 0-5-5t5-5z", dark) + "".join(PackedStringArray([15, 32, 49].map(func(x: int) -> String: return "<circle cx='%d' cy='45' r='3.4' fill='#%s'/>" % [x, color.to_html(false)])))
	return ""
