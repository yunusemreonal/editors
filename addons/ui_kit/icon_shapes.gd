@tool
## Shapes of the Icon Maker and turning them into SVG.
## A shape is drawn once in a 64×64 box; {m} is the main color, {l} its light side, {d} its dark side,
## {s} the second color and {sl} / {sd} its light and dark sides.
## The settings are written inside the SVG file, so an icon can be opened and changed again later.

const MARK := "<!--icon_maker "

const START := {
	"shape": "ingot", "color": "#aab4be", "second": "#8a6238", "shading": 0.22, "outline": 3.0,
	"size": 1.0, "turn": 0, "flip": false, "level": 0, "back": "none", "back_color": "#3d4a55",
}
const BACKS := {"none": "None", "circle": "Circle", "square": "Square", "shield": "Shield"}

const SHAPES := {
	"ingot": ["Ingot", "<path d='M8 46l8-18h32l8 18z' fill='{m}'/><path d='M16 28l5-8h22l5 8z' fill='{l}'/><path d='M8 46l8-18h7l-6 18z' fill='{d}' stroke='none'/><path d='M8 46l8-18h32l8 18z' fill='none'/>"],
	"ingots": ["Ingots", "<path d='M5 50l6-15h16l6 15zM31 50l6-15h16l6 15zM18 33l6-15h16l6 15z' fill='{m}'/><path d='M11 35l3-5h10l3 5zM37 35l3-5h10l3 5zM24 18l3-5h10l3 5z' fill='{l}'/>"],
	"plate": ["Plate", "<path d='M6 38l22-14 30 8-22 16z' fill='{l}'/><path d='M6 38v6l30 10v-6zM36 48v6l22-16v-6z' fill='{d}'/><path d='M20 37l10-6M30 40l10-6' fill='none' stroke='{m}' stroke-width='2.5'/>"],
	"sheets": ["Sheets", "<path d='M8 44l22-12 26 7-22 13z' fill='{d}'/><path d='M8 35l22-12 26 7-22 13z' fill='{m}'/><path d='M8 26l22-12 26 7-22 13z' fill='{l}'/>"],
	"rods": ["Rods", "<path d='M10 44l32-32 6 6-32 32zM18 52l32-32 6 6-32 32z' fill='{m}'/><path d='M13 41l29-29 3 3-29 29zM21 49l29-29 3 3-29 29z' fill='{l}' stroke='none'/><path d='M10 44l32-32 6 6-32 32zM18 52l32-32 6 6-32 32z' fill='none'/><path d='M22 26l16 16' fill='none' stroke='{s}' stroke-width='4'/>"],
	"pipe": ["Pipe", "<path d='M10 24h28c8 0 14 6 14 14v16H38V40c0-1-1-2-2-2H10z' fill='{m}'/><path d='M12 27h26c5 0 10 3 11 9' fill='none' stroke='{l}' stroke-width='4'/><path d='M6 20h8v22H6zM34 50h22v8H34z' fill='{d}'/>"],
	"coil": ["Wire coil", "<ellipse cx='32' cy='46' rx='20' ry='8' fill='{s}'/><path d='M17 18h30v26H17z' fill='{m}'/><path d='M17 24h30M17 31h30M17 38h30' fill='none' stroke='{d}' stroke-width='2.5'/><path d='M17 18v26M47 18v26' fill='none'/><ellipse cx='32' cy='17' rx='20' ry='8' fill='{sl}'/><ellipse cx='32' cy='17' rx='6' ry='2.5' fill='{sd}'/><path d='M47 40c8 0 8 10 13 8' fill='none' stroke='{m}' stroke-width='3'/>"],
	"gear": ["Gear", "<path d='M26.7 12.7L27.4 5.4L36.6 5.4L37.3 12.7L41.9 14.6L47.6 10.0L54.0 16.4L49.4 22.1L51.3 26.7L58.6 27.4L58.6 36.6L51.3 37.3L49.4 41.9L54.0 47.6L47.6 54.0L41.9 49.4L37.3 51.3L36.6 58.6L27.4 58.6L26.7 51.3L22.1 49.4L16.4 54.0L10.0 47.6L14.6 41.9L12.7 37.3L5.4 36.6L5.4 27.4L12.7 26.7L14.6 22.1L10.0 16.4L16.4 10.0L22.1 14.6z' fill='{m}'/><circle cx='32' cy='32' r='14' fill='{l}'/><circle cx='32' cy='32' r='6' fill='{o}'/>"],
	"bolt": ["Bolt", "<path d='M25 26h14v30H25z' fill='{m}'/><path d='M25 34l14-4M25 42l14-4M25 50l14-4' fill='none' stroke='{d}' stroke-width='3'/><path d='M25 26v30h14V26' fill='none'/><path d='M14 14l6-6h24l6 6v8l-5 5H19l-5-5z' fill='{l}'/><path d='M25 9v17M39 9v17' fill='none' stroke='{d}' stroke-width='2.5'/>"],
	"spring": ["Spring", "<path d='M16 12h32M16 52h32M18 13l28 9-28 7 28 8-28 7 28 7' fill='none' stroke='{o}' stroke-width='9'/><path d='M16 12h32M16 52h32M18 13l28 9-28 7 28 8-28 7 28 7' fill='none' stroke='{m}' stroke-width='4'/>"],
	"ore": ["Ore", "<path d='M8 50l5-18 12-6 5-12 14-2 6 14 8 12-3 14z' fill='{s}'/><path d='M8 50l5-18 9 6 4 14z' fill='{sd}' stroke='none'/><path d='M8 50l5-18 12-6 5-12 14-2 6 14 8 12-3 14z' fill='none'/><path d='M30 18l8-2 3 7-7 4zM18 36l8-3 4 7-7 5zM39 34l8 1 2 8-8 2z' fill='{m}' stroke-width='2'/><path d='M32 19l5-1 1 3zM20 37l5-2 1 3zM41 36l5 1 0 2z' fill='{l}' stroke='none'/>"],
	"lumps": ["Lumps", "<path d='M6 52l5-15 12-4 9 8-2 11zM30 52l4-13 10-7 11 6 3 14zM18 32l7-14 14 1 5 12-10 9-11-2z' fill='{m}'/><path d='M25 20l12 1 3 6-8-2zM14 39l8-3 4 4-7 1zM38 41l7-5 7 4-7 2z' fill='{l}' stroke='none'/>"],
	"powder": ["Powder", "<path d='M6 52c4-6 10-10 14-18 4-7 8-14 12-14s8 7 12 14c4 8 10 12 14 18z' fill='{m}'/><path d='M32 20c4 0 8 7 12 14 4 8 10 12 14 18H42c2-8-4-20-10-32z' fill='{d}' stroke='none'/><path d='M6 52c4-6 10-10 14-18 4-7 8-14 12-14s8 7 12 14c4 8 10 12 14 18z' fill='none'/><path d='M22 42l1 0M29 32l1 0M27 47l1 0M18 48l1 0M34 40l1 0' fill='none' stroke='{l}' stroke-width='3.5'/>"],
	"gem": ["Gem", "<path d='M18 12h28l12 14-26 30L6 26z' fill='{m}'/><path d='M18 12l6 14h16l6-14z' fill='{l}' stroke='none'/><path d='M40 26h18L32 56z' fill='{d}' stroke='none'/><path d='M18 12h28l12 14-26 30L6 26z' fill='none'/><path d='M6 26h52M24 26l8 30 8-30M18 12l6 14 8-14 8 14 6-14' fill='none' stroke-width='2'/>"],
	"brick": ["Bricks", "<path d='M6 36h24v16H6zM32 36h26v16H32zM18 18h28v16H18z' fill='{m}'/><path d='M8 38h20v4H8zM34 38h22v4H34zM20 20h24v4H20z' fill='{l}' stroke='none'/>"],
	"log": ["Log", "<path d='M16 16l34 10c6 2 8 8 6 14s-8 9-14 8L10 40z' fill='{m}'/><path d='M26 22l22 6M24 38l18 5M34 32l14 4' fill='none' stroke='{d}' stroke-width='2.5'/><ellipse cx='15' cy='28' rx='9' ry='12.5' fill='{sl}'/><ellipse cx='15' cy='28' rx='4' ry='6' fill='none' stroke='{sd}' stroke-width='2.5'/>"],
	"planks": ["Planks", "<path d='M6 40l36-8 16 6-36 10z' fill='{l}'/><path d='M6 40v7l16 8v-7zM22 48v7l36-10v-7z' fill='{d}'/><path d='M6 24l36-8 16 6-36 10z' fill='{l}'/><path d='M6 24v7l16 8v-7zM22 32v7l36-10v-7z' fill='{m}'/><path d='M18 25l18-4M30 27l12-3' fill='none' stroke='{d}' stroke-width='2'/>"],
	"crate": ["Crate", "<path d='M10 12h44v42H10z' fill='{m}'/><path d='M12 25h40M12 40h40' fill='none' stroke='{d}' stroke-width='2.5'/><path d='M46 18l5 5-31 26-6-5z' fill='{l}' stroke-width='2.5'/><path d='M10 12h44v8H10zM10 46h44v8H10zM10 12h8v42h-8zM46 12h8v42h-8z' fill='{l}' stroke-width='2.5'/>"],
	"barrel": ["Barrel", "<path d='M16 10h32c6 14 6 30 0 44H16c-6-14-6-30 0-44z' fill='{m}'/><path d='M38 11h9c6 13 6 29 0 42h-9c4-13 4-29 0-42z' fill='{d}' stroke='none'/><path d='M16 10h32c6 14 6 30 0 44H16c-6-14-6-30 0-44z' fill='none'/><path d='M13 20h38v6H13zM13 39h38v6H13z' fill='{s}' stroke-width='2.5'/><path d='M21 13v5M20 29v7' fill='none' stroke='{l}' stroke-width='3'/>"],
	"drum": ["Drum", "<path d='M12 14v36c0 5 9 8 20 8s20-3 20-8V14z' fill='{m}'/><path d='M12 28c0 5 9 8 20 8s20-3 20-8M12 41c0 5 9 8 20 8s20-3 20-8' fill='none' stroke='{d}'/><path d='M12 14v36c0 5 9 8 20 8s20-3 20-8V14' fill='none'/><ellipse cx='32' cy='14' rx='20' ry='8' fill='{l}'/><circle cx='40' cy='14' r='2.5' fill='{o}' stroke='none'/><path d='M32 32c5 6 7 8 7 12a7 7 0 0 1-14 0c0-4 2-6 7-12z' fill='{s}' stroke-width='2.5'/>"],
	"bottle": ["Flask", "<path d='M26 10h12v14l14 24c2 5-1 8-5 8H17c-4 0-7-3-5-8l14-24z' fill='#e6eef2'/><path d='M20 36h24l8 13c1 4-1 7-5 7H17c-4 0-6-3-5-7z' fill='{m}' stroke='none'/><circle cx='26' cy='45' r='3' fill='{l}' stroke='none'/><circle cx='36' cy='49' r='2.2' fill='{l}' stroke='none'/><path d='M26 10h12v14l14 24c2 5-1 8-5 8H17c-4 0-7-3-5-8l14-24z' fill='none'/><path d='M23 6h18v6H23z' fill='{s}'/>"],
	"canister": ["Canister", "<path d='M12 18h28l12 10v28H12z' fill='{m}'/><path d='M16 22h4v30h-4z' fill='{l}' stroke='none'/><path d='M18 8h18v10H18z' fill='none'/><path d='M42 8h10v11H42z' fill='{s}'/><path d='M22 30l20 18M42 30L22 48' fill='none' stroke='{d}' stroke-width='4'/>"],
	"can": ["Can", "<path d='M14 14v36c0 4 8 7 18 7s18-3 18-7V14z' fill='{m}'/><path d='M14 24v18c0 4 8 7 18 7s18-3 18-7V24c0 4-8 7-18 7s-18-3-18-7z' fill='{s}' stroke-width='2.5'/><ellipse cx='32' cy='14' rx='18' ry='7' fill='{l}'/><ellipse cx='32' cy='14' rx='11' ry='3.5' fill='none' stroke-width='2'/>"],
	"sack": ["Sack", "<path d='M22 18c-10 8-16 20-14 30 1 7 8 8 24 8s23-1 24-8c2-10-4-22-14-30z' fill='{m}'/><path d='M42 18c10 8 16 20 14 30-1 6-6 8-16 8 6-10 6-26-2-38z' fill='{d}' stroke='none'/><path d='M22 18c-10 8-16 20-14 30 1 7 8 8 24 8s23-1 24-8c2-10-4-22-14-30z' fill='none'/><path d='M22 18l-6-10 9 3 7-4 7 4 9-3-6 10z' fill='{l}'/><path d='M20 19h24' fill='none' stroke='{s}' stroke-width='5'/><circle cx='30' cy='39' r='7' fill='{s}' stroke-width='2.5'/>"],
	"cloth": ["Cloth roll", "<path d='M20 14h32v34H20z' fill='{m}'/><path d='M20 42h32v16l-5-4-5 4-6-4-5 4-6-4-5 4z' fill='{l}'/><path d='M20 24h32M20 33h32' fill='none' stroke='{d}' stroke-width='2.5'/><ellipse cx='18' cy='30' rx='10' ry='17' fill='{l}'/><path d='M18 20c5 2 6 18 0 19-5-1-5-13 0-13' fill='none' stroke='{d}' stroke-width='2.5'/>"],
	"circuit": ["Circuit", "<path d='M8 12h48v40H8z' fill='{m}'/><path d='M14 20h10v8M14 44h8l6-6M50 20h-8M50 44H40M32 12v8M32 52v-8' fill='none' stroke='{s}' stroke-width='3'/><path d='M22 22h20v20H22z' fill='{o}'/><path d='M26 26h12v4H26z' fill='{l}' stroke='none'/><circle cx='14' cy='20' r='2.5' fill='{s}' stroke='none'/><circle cx='50' cy='20' r='2.5' fill='{s}' stroke='none'/><circle cx='14' cy='44' r='2.5' fill='{s}' stroke='none'/><circle cx='50' cy='44' r='2.5' fill='{s}' stroke='none'/>"],
	"motor": ["Motor", "<path d='M4 30h12v8H4z' fill='{s}'/><path d='M16 16h34v36H16z' fill='{m}'/><path d='M23 17v34M30 17v34M37 17v34' fill='none' stroke='{d}' stroke-width='3'/><path d='M50 20h8v28h-8zM22 8h20v8H22zM18 52h30v5H18z' fill='{l}'/>"],
	"battery": ["Battery", "<path d='M14 16h36v40H14z' fill='{m}'/><path d='M14 16h36v12H14z' fill='{s}'/><path d='M24 8h16v8H24z' fill='{l}'/><path d='M35 31l-9 12h6l-3 10 10-13h-6z' fill='{l}' stroke-width='2'/>"],
	"bulb": ["Bulb", "<path d='M32 6c11 0 19 8 19 18 0 8-5 11-8 18H21c-3-7-8-10-8-18C13 14 21 6 32 6z' fill='{m}'/><path d='M20 24c0-7 5-11 11-11' fill='none' stroke='{l}' stroke-width='4'/><path d='M22 42h20v6H22zM24 48h16v6H24z' fill='{s}'/>"],
	"shell": ["Shell", "<path d='M22 28C22 16 27 8 32 6c5 2 10 10 10 22z' fill='{s}'/><path d='M22 28h20v24H22z' fill='{m}'/><path d='M26 30h4v20h-4z' fill='{l}' stroke='none'/><path d='M19 52h26v6H19z' fill='{d}'/>"],
	"tool": ["Wrench", "<path d='M44 8c-8-3-16 3-15 12L10 40c-7 6 2 16 9 10l20-19c9 1 15-7 12-15l-8 7-7-2-1-7z' fill='{m}'/><circle cx='16' cy='45' r='2.5' fill='{o}' stroke='none'/><path d='M20 38l14-14' fill='none' stroke='{l}' stroke-width='4'/>"],
	"tire": ["Tire", "<circle cx='32' cy='32' r='25' fill='{m}'/><circle cx='32' cy='32' r='14' fill='{s}'/><circle cx='32' cy='32' r='4' fill='{o}'/><path d='M12 25c3-8 9-12 16-13' fill='none' stroke='{l}' stroke-width='4'/>"],
	"food": ["Bread", "<path d='M8 34c-4-8 4-16 14-16h20c10 0 18 8 14 16l-3 2v14c0 3-2 4-4 4H15c-2 0-4-1-4-4V36z' fill='{m}'/><path d='M20 24l6 8M30 24l6 8M40 24l6 8' fill='none' stroke='{l}' stroke-width='4'/>"],
	"box": ["Package", "<path d='M8 22l24-10 24 10v24L32 58 8 46z' fill='{m}'/><path d='M8 22l24 11 24-11-24-10z' fill='{l}' stroke='none'/><path d='M32 33l24-11v24L32 58z' fill='{d}' stroke='none'/><path d='M8 22l24-10 24 10v24L32 58 8 46zM8 22l24 11 24-11M32 33v25' fill='none'/><path d='M20 17l24 11v8' fill='none' stroke='{s}' stroke-width='4'/>"],
	"book": ["Blueprint", "<path d='M10 12h38v40H10z' fill='{m}'/><path d='M16 20h14v10H16zM36 20h6v24M16 38h14M16 44h10' fill='none' stroke='{l}' stroke-width='2.5'/><path d='M48 12c8 0 8 9 0 9M48 12v40c-7 0-7 6 0 6 9 0 7-10 7-38' fill='{l}'/>"],
	"machine": ["Machine", "<path d='M8 26h30v30H8z' fill='{m}'/><path d='M38 36h18v20H38z' fill='{d}'/><path d='M14 8h8v18h-8z' fill='{s}'/><circle cx='23' cy='41' r='9' fill='{l}'/><circle cx='23' cy='41' r='3.5' fill='{o}'/><path d='M43 42h8v6h-8z' fill='{s}' stroke-width='2'/><path d='M28 12c4-6 8 0 12-4' fill='none' stroke='{l}'/>"],
}

const OUTLINE := "#2b2118"


## The picture as SVG text. The settings are kept inside.
static func svg(settings: Dictionary) -> String:
	var all := START.merged(settings, true)
	var amount: float = all["shading"]
	var main := Color(str(all["color"]))
	var second := Color(str(all["second"]))
	var colors := {
		"m": "#" + main.to_html(false), "l": _hex(main.lerp(Color.WHITE, amount * 1.3)), "d": _hex(main.lerp(Color("#1a1420"), amount * 1.3)),
		"s": "#" + second.to_html(false), "sl": _hex(second.lerp(Color.WHITE, amount * 1.3)), "sd": _hex(second.lerp(Color("#1a1420"), amount * 1.3)),
		"o": OUTLINE,
	}
	var shape: String = all["shape"] if SHAPES.has(all["shape"]) else "ingot"
	var body: String = str(SHAPES[shape][1]).format(colors)
	var back := ""
	var room := 1.0
	var back_color := str(all["back_color"])
	match all["back"]:
		"circle":
			back = "<circle cx='32' cy='32' r='30' fill='%s'/>" % back_color
			room = 0.66
		"square":
			back = "<path d='M8 3h48c3 0 5 2 5 5v48c0 3-2 5-5 5H8c-3 0-5-2-5-5V8c0-3 2-5 5-5z' fill='%s'/>" % back_color
			room = 0.74
		"shield":
			back = "<path d='M4 5h56v28c0 14-12 22-28 28C16 55 4 47 4 33z' fill='%s'/>" % back_color
			room = 0.62
	var wide: float = float(all["size"]) * room
	var mirror := -1.0 if all["flip"] else 1.0
	var place := "translate(32 %s) rotate(%d) scale(%s %s) translate(-32 -32)" % [_n(29.0 if all["back"] == "shield" else 32.0), int(all["turn"]), _n(wide * mirror), _n(wide)]
	var line := "stroke='%s' stroke-width='%s' stroke-linejoin='round' stroke-linecap='round'" % [OUTLINE, _n(all["outline"])]
	var level := ""
	for i in int(all["level"]):
		level += "<path d='M%d 50l4 4-4 4-4-4z' fill='#f2c94c' stroke-width='2'/>" % (56 - i * 10)
	return "<svg xmlns='http://www.w3.org/2000/svg' width='128' height='128' viewBox='0 0 64 64'>%s%s--><g %s>%s<g transform='%s'>%s</g>%s</g></svg>\n" % [
		MARK, JSON.stringify(all), line, back, place, body, level]


static func _hex(color: Color) -> String:
	return "#" + color.to_html(false)


static func _n(number: float) -> String:
	return String.num(number, 3)


## Settings of an icon made here; empty for any other file.
static func read(file: String) -> Dictionary:
	if file.get_extension() != "svg" or not FileAccess.file_exists(file):
		return {}
	var text := FileAccess.get_file_as_string(file)
	var from := text.find(MARK)
	if from < 0:
		return {}
	from += MARK.length()
	var data: Variant = JSON.parse_string(text.substr(from, text.find("-->", from) - from))
	return START.merged(data, true) if data is Dictionary else {}


## The picture for the screen. pixels: width and height.
static func picture(settings: Dictionary, pixels := 128) -> ImageTexture:
	var image := Image.new()
	if image.load_svg_from_string(svg(settings), pixels / 128.0) != OK:
		return null
	return ImageTexture.create_from_image(image)


## A pixel drawing painted in another color: dark lines stay, the rest takes shades of the color.
static func tinted(drawing: Image, color: Color) -> Image:
	var image := drawing.duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	var low := 1.0
	var high := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.1 and pixel.get_luminance() > 0.2:
				low = minf(low, pixel.get_luminance())
				high = maxf(high, pixel.get_luminance())
	var dark := color.lerp(Color("#1a1420"), 0.4)
	var light := color.lerp(Color.WHITE, 0.4)
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a <= 0.1 or pixel.get_luminance() <= 0.2:
				continue
			var at := inverse_lerp(low, high, pixel.get_luminance()) if high - low > 0.02 else 0.5
			var paint := dark.lerp(color, at * 2.0) if at < 0.5 else color.lerp(light, at * 2.0 - 1.0)
			paint.a = pixel.a
			image.set_pixel(x, y, paint)
	return image
