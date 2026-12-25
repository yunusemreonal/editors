@tool
extends RefCounted
## Finds the Place nodes of all scenes of the project.

const SCRIPT := "res://mechanics/characters/place.gd"


## Scenes that have places: ["res://scenes/village.tscn"]
static func scenes(folder := "res://") -> PackedStringArray:
	var result := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["tscn", "scn"] and _has_places(folder.path_join(file)):
			result.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		if not inner.begins_with(".") and inner != "addons":
			result.append_array(scenes(folder.path_join(inner)))
	return result


static func _has_places(file: String) -> bool:
	for used in ResourceLoader.get_dependencies(file):
		var path := used.get_slice("::", 2) if used.contains("::") else used
		if path == SCRIPT or used.begins_with("uid://") and ResourceUID.has_id(ResourceUID.text_to_id(used.get_slice("::", 0))) \
				and ResourceUID.get_id_path(ResourceUID.text_to_id(used.get_slice("::", 0))) == SCRIPT:
			return true
	return false


## Places in a scene that was made with instantiate(): key -> where it is
static func in_scene(scene: Node, file: String) -> Dictionary:
	var result := {}
	for node in scene.find_children("*", "Marker2D", true, false):
		if node is Place:
			var at := Transform2D.IDENTITY
			var walk: Node = node
			while walk is Node2D:
				at = walk.transform * at
				walk = walk.get_parent() if walk != scene else null
			result[Place.key_of(file, node.name)] = at.origin
	return result
