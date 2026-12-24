@tool
extends Node2D
## Scatters the pictures added to terrains (tree, bush, rock...) over the regions. MapView uses it by itself.

const MapData = preload("map_data.gd")
const SpriteShader = preload("map_sprites.gdshader")
enum Split { SINGLE, GRID, GAPS }
const SPLIT_NAMES := ["Single picture", "Grid", "Split at the gaps"]
## Scatter settings of a terrain. Missing in old maps; read the value with setting().
const DEFAULTS := {
	"sprite_size": 8.0, "sprite_gap": 7.0, "sprite_random": 0.9, "sprite_cluster": 0.0,
	"sprite_vary": 0.3, "sprite_flip": true, "sprite_smooth": false, "sprite_seed": 0,
}
const CHUNK := 128
const MAX_IMAGES := 255
const MAX_SIDE := 256

var shader_material := ShaderMaterial.new()

var _map: MapData
var _info_key := 0
var _atlas_key := 0
## Terrain key -> {code, gap, size, random, cluster, vary, flip, smooth, salt, images: [{index, aspect, height, weight}], total}
var _brushes := {}
## Province -> key of the terrain whose pictures are scattered on it.
var _brush_of := {}
var _chunks := {}
var _queue := {}
var _tallest := 0.0
## Cut-out pictures; the file should not be read again whenever a setting changes.
var _cuts := {}
var _mesh: ArrayMesh
var _noise := FastNoiseLite.new()


func _init() -> void:
	shader_material.shader = SpriteShader
	material = shader_material
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_octaves = 2
	_noise.frequency = 1.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	# The foot of the picture is at point (0, 0).
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -1, 0), Vector3(0.5, -1, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static func setting(pattern: Dictionary, key: String) -> Variant:
	return pattern.get(key, DEFAULTS[key])


## Number of scattered pictures.
func count() -> int:
	var total := 0
	for chunk: Dictionary in _chunks.values():
		total += chunk["mesh"].instance_count
	return total


## Pictures on disk changed; read them again.
func reload() -> void:
	_atlas_key = 0
	_info_key = 0
	_cuts.clear()


## Definitions or the terrain of provinces may have changed. codes: terrain key -> shader number.
func refresh_info(map: MapData, codes: Dictionary) -> void:
	var used := {}
	for key: String in codes:
		var terrain: Dictionary = map.terrains[key]
		if not terrain.get("sprites", []).is_empty():
			used[key] = {"sprites": terrain["sprites"]}
			# Only the scatter settings: trees of a terrain whose color changed are not spread again.
			for part: String in DEFAULTS:
				used[key][part] = setting(terrain, part)
	var brush_of := {}
	if not used.is_empty():
		for id: int in map.provinces:
			var key: String = map.provinces[id]["terrain"]
			if used.has(key):
				brush_of[id] = key
	var info_key := hash([used, brush_of, codes if used else {}])
	if map == _map and info_key == _info_key:
		return
	_map = map
	_info_key = info_key
	_brush_of = brush_of
	_load_brushes(used, codes)
	refresh_pixels()


func refresh_pixels() -> void:
	if _map == null or not _map.is_valid():
		_clear()
		return
	var grid := Vector2i((Vector2(_map.size) / CHUNK).ceil())
	if _brushes.is_empty():
		_clear()
		return
	for at: Vector2i in _chunks.keys():
		if at.x >= grid.x or at.y >= grid.y:
			_chunks.erase(at)
			queue_redraw()
	for y in grid.y:
		for x in grid.x:
			_queue[Vector2i(x, y)] = true


func _clear() -> void:
	_queue.clear()
	if not _chunks.is_empty():
		_chunks.clear()
		queue_redraw()


## Processes the waiting pieces. Works at most budget milliseconds per frame so that the editor does not stall; 0: all.
func work(budget := 0) -> void:
	if _queue.is_empty():
		return
	var start := Time.get_ticks_msec()
	var pixels := _map.pixels()
	while not _queue.is_empty():
		var at: Vector2i = _queue.keys()[0]
		_queue.erase(at)
		_build_chunk(at, pixels)
		if budget > 0 and Time.get_ticks_msec() - start >= budget:
			break


## Turns off needless drawing depending on the zoom on screen.
func set_zoom(zoom: float) -> void:
	visible = _tallest * zoom > 2.5


func _draw() -> void:
	var order := _chunks.keys()
	# A lower picture stands in front of the one above it.
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for at: Vector2i in order:
		if _chunks[at]["mesh"].instance_count > 0:
			draw_multimesh(_chunks[at]["mesh"], null)


func _build_chunk(at: Vector2i, pixels: PackedInt32Array) -> void:
	var area := Rect2i(at * CHUNK, Vector2i.ONE * CHUNK).intersection(Rect2i(Vector2i.ZERO, _map.size))
	# Pictures may stick out a little into the next piece; the signature covers that too.
	var around := area.grow(16).intersection(Rect2i(Vector2i.ZERO, _map.size))
	var key := _info_key
	for y in range(around.position.y, around.end.y):
		var row := y * _map.size.x
		key = hash([key, pixels.slice(row + around.position.x, row + around.end.x)])
	if _chunks.has(at) and _chunks[at]["key"] == key:
		return
	var order := PackedVector2Array()
	var data := PackedFloat32Array()
	for name_key: String in _brushes:
		_scatter(_brushes[name_key], name_key, area, pixels, order, data)
	order.sort()
	var buffer := PackedFloat32Array()
	for item in order:
		buffer.append_array(data.slice(int(item.y) * 12, int(item.y) * 12 + 12))
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_custom_data = true
	mesh.mesh = _mesh
	mesh.instance_count = order.size()
	if order.size() > 0:
		mesh.buffer = buffer
	_chunks[at] = {"key": key, "mesh": mesh}
	queue_redraw()


func _scatter(brush: Dictionary, brush_key: String, area: Rect2i, pixels: PackedInt32Array, order: PackedVector2Array, data: PackedFloat32Array) -> void:
	var gap: float = brush["gap"]
	var width := _map.size.x
	var bounds := Rect2(Vector2.ZERO, _map.size)
	var limit := lerpf(-1.0, 0.3, brush["cluster"])
	var random := RandomNumberGenerator.new()
	for cy in range(ceili(area.position.y / gap), ceili(area.end.y / gap)):
		for cx in range(ceili(area.position.x / gap), ceili(area.end.x / gap)):
			# Every cell has its own randomness: painting one place does not move the other pictures.
			random.seed = hash(Vector3i(cx, cy, brush["salt"]))
			var shift: Vector2 = Vector2(random.randf() - 0.5, random.randf() - 0.5) * brush["random"] * 1.3
			var foot: Vector2 = (Vector2(cx + 0.5 + (0.25 if cy % 2 else -0.25), cy + 0.5) + shift) * gap
			if not bounds.has_point(foot):
				continue
			var id := pixels[int(foot.y) * width + int(foot.x)] & 0xFFFFFF
			if _brush_of.get(id, "") != brush_key:
				continue
			if brush["cluster"] > 0.0 and _noise.get_noise_2dv(foot / (gap * 7.0)) < limit:
				continue
			var image := _pick(brush, random.randf())
			var height: float = image["height"] * (1.0 + (random.randf() * 2.0 - 1.0) * brush["vary"] * 0.7)
			var wide: float = height * image["aspect"]
			# No picture is placed if its trunk is on a border line or in a neighboring province.
			var left := foot + Vector2(-wide * 0.3 - 1.0, 0.0)
			var right := foot + Vector2(wide * 0.3 + 1.0, 0.0)
			var below := foot + Vector2(0.0, 1.5)
			if not _is_inside(left, id, pixels, bounds) or not _is_inside(right, id, pixels, bounds) or not _is_inside(below, id, pixels, bounds):
				continue
			if brush["flip"] and random.randf() < 0.5:
				wide = -wide
			order.append(Vector2(foot.y, data.size() / 12))
			data.append_array(PackedFloat32Array([
				wide, 0.0, 0.0, foot.x, 0.0, height, 0.0, foot.y,
				image["index"], id / 1024, id % 1024, brush["code"] + (32 if brush["smooth"] else 0)]))


func _is_inside(point: Vector2, id: int, pixels: PackedInt32Array, bounds: Rect2) -> bool:
	return bounds.has_point(point) and pixels[int(point.y) * _map.size.x + int(point.x)] & 0xFFFFFF == id


static func _pick(brush: Dictionary, chance: float) -> Dictionary:
	var left: float = chance * brush["total"]
	for image: Dictionary in brush["images"]:
		left -= image["weight"]
		if left <= 0.0:
			return image
	return brush["images"][-1]


# --- Pictures -----------------------------------------------------------------


func _load_brushes(used: Dictionary, codes: Dictionary) -> void:
	_brushes.clear()
	_tallest = 0.0
	var images: Array[Image] = []
	var sources := []
	for key: String in used:
		var pattern: Dictionary = used[key]
		var brush := {
			"code": codes[key], "gap": maxf(setting(pattern, "sprite_gap"), 1.5), "random": setting(pattern, "sprite_random"),
			"cluster": setting(pattern, "sprite_cluster"), "vary": setting(pattern, "sprite_vary"), "flip": setting(pattern, "sprite_flip"),
			"smooth": setting(pattern, "sprite_smooth"), "salt": hash([key, int(setting(pattern, "sprite_seed"))]) & 0x7FFFFFFF, "images": [], "total": 0.0,
		}
		for sprite: Dictionary in pattern["sprites"]:
			var source := [sprite["file"], sprite["split"], sprite["columns"], sprite["rows"]]
			if not _cuts.has(source):
				_cuts[source] = cut(sprite)
			var parts: Array[Image] = _cuts[source]
			if parts.is_empty() or sprite["weight"] <= 0.0 or images.size() + parts.size() > MAX_IMAGES:
				continue
			sources.append(source)
			var tallest := 1.0
			for part in parts:
				tallest = maxf(tallest, part.get_height())
			for part in parts:
				# A bush in the same file stays bush-sized next to the tree.
				var height: float = setting(pattern, "sprite_size") * sprite["size"] * part.get_height() / tallest
				brush["images"].append({"index": images.size(), "aspect": float(part.get_width()) / part.get_height(), "height": height, "weight": sprite["weight"] / parts.size()})
				_tallest = maxf(_tallest, height * (1.0 + 0.7 * brush["vary"]))
				images.append(part)
			brush["total"] += sprite["weight"]
		if not brush["images"].is_empty():
			_brushes[key] = brush
	if images.is_empty() or hash(sources) == _atlas_key:
		return
	_atlas_key = hash(sources)
	_make_atlas(images)


func _make_atlas(images: Array[Image]) -> void:
	const PAD := 4
	var sizes := PackedVector2Array()
	var small: Array[Image] = []
	for image in images:
		var copy := image.duplicate() as Image
		var side := maxi(copy.get_width(), copy.get_height())
		if side > MAX_SIDE:
			copy.resize(maxi(1, copy.get_width() * MAX_SIDE / side), maxi(1, copy.get_height() * MAX_SIDE / side), Image.INTERPOLATE_LANCZOS)
		copy.fix_alpha_edges()
		small.append(copy)
		sizes.append(Vector2(copy.get_size() + Vector2i.ONE * PAD * 2))
	var plan := Geometry2D.make_atlas(sizes)
	var extent: Vector2i = plan["size"]
	var atlas := Image.create_empty(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	var rects := Image.create_empty(images.size(), 1, false, Image.FORMAT_RGBAF)
	for i in small.size():
		var at := Vector2i(plan["points"][i]) + Vector2i.ONE * PAD
		atlas.blit_rect(small[i], Rect2i(Vector2i.ZERO, small[i].get_size()), at)
		rects.set_pixel(i, 0, Color(float(at.x) / extent.x, float(at.y) / extent.y, float(small[i].get_width()) / extent.x, float(small[i].get_height()) / extent.y))
	atlas.generate_mipmaps()
	var texture := ImageTexture.create_from_image(atlas)
	shader_material.set_shader_parameter("atlas_sharp", texture)
	shader_material.set_shader_parameter("atlas_smooth", texture)
	shader_material.set_shader_parameter("rects", ImageTexture.create_from_image(rects))


static func load_image(file: String) -> Image:
	var image: Image
	if ResourceLoader.exists(file):
		var texture := load(file) as Texture2D
		image = texture.get_image() if texture else null
	elif FileAccess.file_exists(file):
		# Just copied into the project, Godot has not imported it yet.
		image = Image.load_from_file(ProjectSettings.globalize_path(file))
	if image == null or image.is_empty() or (image.is_compressed() and image.decompress() != OK):
		return null
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


## The separate pictures in the file, with empty edges cropped.
static func cut(sprite: Dictionary) -> Array[Image]:
	var result: Array[Image] = []
	var image := load_image(sprite["file"])
	if image == null:
		return result
	var areas: Array[Rect2i] = []
	match int(sprite["split"]):
		Split.GRID:
			var cells := Vector2i(clampi(sprite["columns"], 1, image.get_width()), clampi(sprite["rows"], 1, image.get_height()))
			for y in cells.y:
				for x in cells.x:
					var from := Vector2i(x, y) * image.get_size() / cells
					areas.append(Rect2i(from, (Vector2i(x, y) + Vector2i.ONE) * image.get_size() / cells - from))
		Split.GAPS:
			_cut_gaps(image, Rect2i(Vector2i.ZERO, image.get_size()), areas)
		_:
			areas.append(Rect2i(Vector2i.ZERO, image.get_size()))
	for area in areas:
		var part := image.get_region(area)
		var content := part.get_used_rect()
		if content.has_area() and result.size() < MAX_IMAGES:
			result.append(part.get_region(content))
	return result


## Splits the area along fully transparent rows and columns until single pictures remain.
static func _cut_gaps(image: Image, area: Rect2i, found: Array[Rect2i]) -> void:
	if found.size() >= MAX_IMAGES:
		return
	var content := image.get_region(area).get_used_rect()
	if not content.has_area():
		return
	area = Rect2i(area.position + content.position, content.size)
	for upright in [false, true]:
		var length := area.size.x if upright else area.size.y
		var pieces: Array[Rect2i] = []
		var start := 0
		for i in length + 1:
			var line := Rect2i(area.position.x + i, area.position.y, 1, area.size.y) if upright else Rect2i(area.position.x, area.position.y + i, area.size.x, 1)
			if i == length or image.get_region(line).is_invisible():
				if i > start:
					pieces.append(Rect2i(area.position.x + start, area.position.y, i - start, area.size.y) if upright else Rect2i(area.position.x, area.position.y + start, area.size.x, i - start))
				start = i + 1
		if pieces.size() > 1:
			for piece in pieces:
				_cut_gaps(image, piece, found)
			return
	found.append(area)
