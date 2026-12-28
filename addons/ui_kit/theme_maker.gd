@tool
## Whole themes from a few colors, and a check whether their texts can be read.
extends RefCounted

const Lists = preload("theme_lists.gd")
const Looks = preload("kit_theme.gd")

## Pairs that must be readable: [name, text color, color behind it, how different they must be at least]
const PAIRS := [
	["Text", "text", "back", 4.5], ["Muted text", "dim", "back", 3.0], ["Accent", "accent", "back", 2.5],
	["Title text", "header_text", "header", 4.0], ["Button text", "button_text", "button", 4.0],
]


## A look made from the color behind everything and the color that stands out. Everything else of `from` stays.
static func from_colors(back: Color, accent: Color, from: Dictionary = {}) -> Dictionary:
	var look := from.duplicate(true)
	var dark := back.get_luminance() < 0.4
	var hue := accent.h if back.s < 0.06 else back.h
	look["back"] = Color(back, 1.0)
	look["accent"] = Color(accent, 1.0)
	look["edge"] = back.lerp(accent, 0.55) if dark else back.darkened(0.45).lerp(accent, 0.35)
	look["header"] = back.lerp(accent, 0.22).darkened(0.05) if dark else back.lerp(accent, 0.25).darkened(0.06)
	look["button"] = back.lightened(0.13).lerp(accent, 0.06) if dark else back.darkened(0.11).lerp(accent, 0.05)
	look["text"] = Color.from_hsv(hue, 0.05, 0.96) if dark else Color.from_hsv(hue, 0.45, 0.13)
	look["dim"] = (look["text"] as Color).lerp(back, 0.38)
	look["header_text"] = Color.from_hsv(accent.h, minf(accent.s, 0.14), 1.0) if dark else Color.from_hsv(accent.h, 0.55, 0.2)
	look["button_text"] = look["text"]
	look.erase("skins")
	return readable(look)


## How different two colors are to the eye: 1 (the same) to 21 (black and white).
static func contrast(one: Color, other: Color) -> float:
	var a := one.srgb_to_linear().get_luminance()
	var b := other.srgb_to_linear().get_luminance()
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)


## What is hard to read: [[name, key of the text color, contrast, how much it should be], ...]
static func problems(look: Dictionary) -> Array:
	var result := []
	for pair: Array in PAIRS:
		var now := contrast(Looks.value(look, pair[1]), Looks.value(look, pair[2]))
		if now < pair[3] - 0.05:
			result.append([pair[0], pair[1], now, pair[3]])
	return result


## The same look with its text colors made lighter or darker until they can be read.
static func readable(look: Dictionary) -> Dictionary:
	var result := look.duplicate(true)
	for pair: Array in PAIRS:
		var behind: Color = Looks.value(result, pair[2])
		var color: Color = Looks.value(result, pair[1])
		var to := Color.WHITE if contrast(Color.WHITE, behind) > contrast(Color.BLACK, behind) else Color.BLACK
		for step in 20:
			if contrast(color, behind) >= pair[3]:
				break
			color = color.lerp(to, 0.12)
		result[pair[1]] = color
	return result


## Two colors that go together. dark: a dark theme.
static func random_pair(dark: bool) -> Array:
	var hue := randf()
	var back := Color.from_hsv(hue, randf_range(0.2, 0.55), randf_range(0.12, 0.24)) if dark else Color.from_hsv(hue, randf_range(0.03, 0.25), randf_range(0.88, 0.98))
	var far: float = [0.5, 0.42, 0.58, 0.33, 0.08].pick_random()
	return [back, Color.from_hsv(fposmod(hue + far, 1.0), randf_range(0.6, 0.85), randf_range(0.8, 0.95) if dark else randf_range(0.45, 0.65))]


## The main dark (or light) color of a picture and the color that stands out most in it.
static func from_picture(picture: Image, dark := true) -> Array:
	var small := picture.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.convert(Image.FORMAT_RGBA8)
	small.resize(48, 48, Image.INTERPOLATE_BILINEAR)
	var count := {}
	for y in small.get_height():
		for x in small.get_width():
			var color := small.get_pixel(x, y)
			if color.a < 0.5:
				continue
			var key := Vector3i(roundi(color.h * 18.0) % 18 if color.s > 0.12 else -1, roundi(color.s * 4.0), roundi(color.v * 6.0))
			var sum: Array = count.get_or_add(key, [0, Vector3.ZERO])
			sum[0] += 1
			sum[1] += Vector3(color.r, color.g, color.b)
	var back := Color("#1d2833") if dark else Color("#f2efe8")
	var accent := Color("#d8a93f")
	var best_back := -1.0
	var best_accent := -1.0
	for sum: Array in count.values():
		var mean: Vector3 = sum[1] / sum[0]
		var color := Color(mean.x, mean.y, mean.z)
		var much := sqrt(float(sum[0]))
		var as_back := much * (1.0 - color.v if dark else color.v * (1.0 - color.s))
		if as_back > best_back:
			best_back = as_back
			back = color
		var as_accent := sqrt(much) * color.s * color.v
		if as_accent > best_accent:
			best_accent = as_accent
			accent = color
	# A picture without dark (light) places still gives a dark (light) theme.
	if dark:
		back.v = minf(back.v, 0.26)
	else:
		back = Color.from_hsv(back.h, minf(back.s, 0.3), maxf(back.v, 0.86))
	accent.v = clampf(accent.v, 0.7, 0.95) if dark else clampf(accent.v, 0.35, 0.65)
	return [back, accent]
