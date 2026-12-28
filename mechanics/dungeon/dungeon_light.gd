extends PointLight2D
## The light of a torch, a pool of lava, a crystal. How bright and which color is in DungeonLists.

const ROUND := preload("light.tres")

var _bright := 1.0
var _flickers := 0.0


## null if this gives no light.
static func of(rules: Dictionary, look: DungeonLook) -> PointLight2D:
	if rules["light"] <= 0.0:
		return null
	var made := new()
	made.texture = ROUND
	made.color = rules["light_color"] * look.light
	made.energy = rules["light"]
	made.texture_scale = rules["light_size"]
	made._bright = rules["light"]
	made._flickers = rules["flickers"]
	return made


func _process(_delta: float) -> void:
	if _flickers > 0.0:
		energy = _bright + sin(Time.get_ticks_msec() / 90.0 + global_position.x) * _flickers
