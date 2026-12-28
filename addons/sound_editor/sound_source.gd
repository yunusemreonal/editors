@tool
extends "res://addons/ui_kit/definition_source.gd"
## What Sounds > Definitions shows: channels, groups, kinds of made sounds, waves, scales, the rows of the form, packs.

const Starters = preload("starters.gd")


func editor() -> String:
	return "Sounds"


func lists() -> Array[Dictionary]:
	return [SoundLists.CHANNELS, SoundLists.GROUPS, SoundLists.KINDS, SoundLists.WAVES, SoundLists.SCALES]


func forms() -> Dictionary:
	return {"SoundDef": {"title": "Sounds", "rows": {"words": "Name and note", "group": "Group", "when": "When it plays", "asks": "Only while",
		"files": "Sound files", "loudness": "How it sounds", "limits": "How often", "fades": "Beginning and end", "channel": "Channel"}}}


func numbers() -> PackedStringArray:
	return ["sounds_at_once", "sound_gap", "music_fade"]


func templates() -> Array[Dictionary]:
	return Starters.all()
