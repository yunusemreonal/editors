@tool
class_name Place
extends Marker2D
## Somewhere characters can go: add a Place node to a scene, give it a name and put it where they should stand.
## The Characters screen lists the places of all scenes.

const GROUP := "places"


func _enter_tree() -> void:
	add_to_group(GROUP)
	if Engine.is_editor_hint() and not renamed.is_connected(queue_redraw):
		renamed.connect(queue_redraw)


## Seen only in the editor.
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_circle(Vector2.ZERO, 5.0, Color("#f2d27a"))
	draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 20, Color("#2b2130"), 1.5, true)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(8, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#2b2130"))
	draw_string(font, Vector2(8, 5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f2d27a"))


## "res://scenes/village.tscn", "Well" → "village/Well"
static func key_of(scene_file: String, node_name: String) -> String:
	return scene_file.get_file().get_basename() + "/" + node_name
