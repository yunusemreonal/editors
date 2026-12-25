@tool
class_name CharacterDef
extends Resource
## Someone who speaks. The file name is the key: res://characters/mira.tres -> "mira".
## Edited in the Characters screen of the editor.

const FOLDER := "res://characters/"
const NORMAL := "normal"

## What it thinks of a gift.
enum Taste { LOVES, LIKES, NEUTRAL, DISLIKES }

const TASTE_NAMES := ["Loves", "Likes", "Neutral", "Dislikes"]
## Said if nothing was written: [mood, words]
const USUAL_WORDS := [["happy", "This is wonderful! Thank you!"], ["happy", "Oh, thank you."], ["normal", "Thanks."], ["sad", "Hmm. Thanks... I think."]]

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

## The whole figure, as it walks around in the scenes.
@export var body: Texture2D

@export_group("Day")
## DayPlans. The first one that fits the day is followed. None: it is not in the scenes.
## (Naming the classes DayPlan and TalkLine in this file can make the editor of Godot 4.7 crash while it closes.)
@export var plans: Array[Resource] = []

@export_group("Friendship")
## Name of the variable in res://game/values.gd that counts it: "friendship_mira".
@export var friendship := ""
## Item -> taste. An item that is not here is neutral.
@export var gifts: Dictionary[String, Taste] = {}
## What it says to a gift, as TalkLines: loved, liked, neutral, disliked.
@export var reactions: Array[Resource] = []


func id() -> String:
	return resource_path.get_file().get_basename()


func face(mood: String) -> Texture2D:
	var picture: Texture2D = faces.get(mood)
	return picture if picture else faces.get(NORMAL)


func plan_for(weekday: int, read_value: Callable) -> Resource:
	for plan in plans:
		if plan and plan.fits(weekday, read_value):
			return plan
	return null


func taste(item: String) -> Taste:
	return gifts.get(item, Taste.NEUTRAL)


func reaction(to: Taste) -> Resource:
	if to < reactions.size() and reactions[to] and reactions[to].text:
		return reactions[to]
	var usual: Resource = load("res://mechanics/dialogue/defs/talk_line.gd").new()
	usual.mood = USUAL_WORDS[to][0]
	usual.text = USUAL_WORDS[to][1]
	return usual


## levels: {"Stranger": 0, "Friend": 50}
static func level_name(points: float, levels: Dictionary) -> String:
	var found := ""
	for level: String in levels:
		if points >= levels[level] and (found == "" or levels[level] >= levels[found]):
			found = level
	return found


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
