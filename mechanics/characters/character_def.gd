@tool
class_name CharacterDef
extends Resource
## Someone who speaks. The file name is the key: res://characters/mira.tres -> "mira".
## Edited in the Characters screen of the editor.

const FOLDER := "res://characters/"
const NORMAL := "normal"

## Shown above the words. {player_name} shows a value of the game.
@export var name := "New character"
## Color of the name, and of its boxes in the Talks screen.
@export var color := Color("#e8c27a")
## Mood -> picture. "normal" is used when a mood has no picture.
@export var faces: Dictionary[String, Texture2D] = {"normal": null}
## Short sound heard while its words appear. Empty: silent.
@export var voice: AudioStream
## 1: as recorded, higher: thinner voice.
@export_range(0.3, 3.0, 0.05) var voice_pitch := 1.0


func id() -> String:
	return resource_path.get_file().get_basename()


func face(mood: String) -> Texture2D:
	var picture: Texture2D = faces.get(mood)
	return picture if picture else faces.get(NORMAL)


static func read(key: String) -> CharacterDef:
	var path := FOLDER + key + ".tres"
	return load(path) as CharacterDef if key and ResourceLoader.exists(path) else null


static func all() -> Dictionary[String, CharacterDef]:
	var result: Dictionary[String, CharacterDef] = {}
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in ResourceLoader.list_directory(FOLDER):
			var def := load(FOLDER + file) as CharacterDef if file.ends_with(".tres") else null
			if def:
				result[file.get_basename()] = def
	return result
