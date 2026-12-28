@tool
extends AudioStreamPlayer
## One player for all pages of the editor: a new sound stops the one before.

const FILES := "res://sounds/files/"
const AUDIO := ["wav", "ogg", "mp3", "res", "tres"]

var _last: AudioStream


func hear(def: SoundDef) -> void:
	if def == null or def.streams().is_empty():
		stop()
		return
	var files := def.streams()
	if def.in_turn:
		_last = files[(files.find(_last) + 1) % files.size()]
	else:
		if files.size() > 1:
			files.erase(_last)
		_last = files.pick_random()
	hear_stream(_last, loudness_of(def), def.pitch * (1.0 + randf_range(-def.variation, def.variation)))


## With its group and channel, as in the game.
static func loudness_of(def: SoundDef) -> float:
	return def.loudness() * float(MadeLists.value(SoundLists.CHANNELS, def.channel_key(), "volume")) / 100.0


func hear_stream(what: AudioStream, loud := 0.7, pitch := 1.0) -> void:
	stream = what
	volume_db = linear_to_db(maxf(loud, 0.0001))
	pitch_scale = maxf(pitch, 0.05)
	play()


# --- Files --------------------------------------------------------------------


static func streams(paths: PackedStringArray) -> Array[AudioStream]:
	var result: Array[AudioStream] = []
	for path in paths:
		if path.get_extension().to_lower() in AUDIO and ResourceLoader.exists(path):
			var found := load(path) as AudioStream
			if found:
				result.append(found)
	return result


## Sound files that are dragged in from the FileSystem.
static func dropped(data: Variant) -> Array[AudioStream]:
	if data is Dictionary and data.get("type", "") == "files":
		return streams(PackedStringArray(data["files"]))
	if data is Dictionary and data.get("resource") is AudioStream:
		return [data["resource"]]
	return []


## Every sound file of the project.
static func all_files() -> PackedStringArray:
	var result := PackedStringArray()
	var folders: Array[String] = ["res://"]
	while folders:
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			if not sub.begins_with(".") and sub != "addons":
				folders.append(folder.path_join(sub))
		for name in DirAccess.get_files_at(folder):
			var path := folder.path_join(name)
			if name.get_extension().to_lower() in ["wav", "ogg", "mp3"] or path.begins_with(FILES) and name.get_extension() == "res":
				if ResourceLoader.exists(path):
					result.append(path)
	result.sort()
	return result


## A name that no file has yet.
static func free_name(base: String) -> String:
	var result := base
	var number := 2
	while FileAccess.file_exists(FILES + result + ".res"):
		result = "%s_%d" % [base, number]
		number += 1
	return result


## Is there a file with this name that was not made here? It must not be written over.
static func is_foreign(name: String) -> bool:
	if not ResourceLoader.exists(FILES + name + ".res"):
		return false
	var there: Resource = load(FILES + name + ".res")
	return not ["sound_maker", "tune_maker", "sound_cutter"].any(func(meta: String) -> bool: return there.has_meta(meta))


## Writes a made sound; the same name replaces the old one everywhere it is used. "" if it worked, otherwise what is wrong.
static func write(made: AudioStreamWAV, name: String) -> String:
	if is_foreign(name):
		return "%s.res is another sound; type a different name." % name
	DirAccess.make_dir_recursive_absolute(FILES)
	var path := FILES + name + ".res"
	var places := []
	for def: SoundDef in MadeLists.things_in(SoundDef.FOLDER).values():
		for at in def.files.size():
			if def.files[at] and def.files[at].resource_path == path:
				places.append([def, at])
	if ResourceSaver.save(made, path, ResourceSaver.FLAG_COMPRESS) != OK:
		return "Could not save " + path
	made.take_over_path(path)
	for place: Array in places:
		place[0].files[place[1]] = made
	return ""
