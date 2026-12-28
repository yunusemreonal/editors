@tool
class_name CharacterDef
extends MadeThing
## Someone who speaks. The file name is the key: res://characters/mira.tres -> "mira".
## Edited in the Characters screen of the editor; its lists (moods, tastes, levels...) are in CharacterLists.

const FOLDER := "res://characters/"
const NORMAL := "normal"
const OLD_TASTES := ["loves", "likes", "neutral", "dislikes"]
const KIND := "kind:"
const FRIENDSHIP := "friendship"

## Shown above the words. {player_name} shows a value of the game.
@export var name := "New character"
## Only for you, or for a window about the characters.
@export_multiline var about := ""
## Key of CharacterLists.KINDS.
@export var kind := ""
## Color of the name, and of its boxes in the Talks screen.
@export var color := Color("#e8c27a")
## Mood -> picture. The first mood is used when a mood has no picture.
@export var faces: Dictionary[String, Texture2D] = {}
## Short sound heard while its words appear. Empty: silent.
@export var voice: AudioStream
## 1: as recorded, higher: thinner voice.
@export_range(0.3, 3.0, 0.05) var voice_pitch := 1.0
## Look of the window when it speaks (TalkLists.LOOKS). Empty: the usual one.
@export var look := ""

## The whole figure, as it walks around in the scenes.
@export var body: Texture2D
## Other clothes (CharacterLists.OUTFITS) -> figure
@export var bodies: Dictionary[String, Texture2D] = {}
## Pixels in a second. 0: as in the scene of the villagers.
@export_range(0.0, 1000.0, 5.0, "or_greater") var walk_speed := 0.0

@export_group("Day")
## DayPlans. The first one that fits the day is followed. None: it is not in the scenes.
## (Naming the classes DayPlan, GiftWords and TalkLine in this file can make the editor of Godot 4.7 crash while it closes.)
@export var plans: Array[Resource] = []
@export var birthday_season := ""
@export_range(0, 1000) var birthday_day := 0

@export_group("Friendship")
## What is counted (CharacterLists.FEELINGS) -> name of the variable in res://game/values.gd: {"friendship": "friendship_mira"}
@export var feelings: Dictionary[String, String] = {}
## Item, or "kind:food" -> taste (CharacterLists.TASTES).
@export_storage var gifts: Variant = {}:
	set(to):
		gifts = {}
		for item: String in to:
			gifts[item] = OLD_TASTES[to[item]] if to[item] is int else str(to[item])
## What it says to a gift: GiftWords.
@export var reactions: Array[Resource] = []:
	set(to):
		reactions = to
		# Files of the first version had four lines: loved, liked, neutral, disliked.
		for i in reactions.size():
			if reactions[i] and reactions[i].get("taste") == null:
				var words: Resource = load("res://mechanics/characters/gift_words.gd").new()
				words.taste = OLD_TASTES[i]
				words.mood = reactions[i].mood
				words.text = reactions[i].text
				reactions[i] = words
## Other character -> what it is to this one (CharacterLists.RELATIONS): {"tom": "friend"}
@export var relations: Dictionary[String, String] = {}

## The variable that counts friendship; "" if it is not counted.
var friendship: String:
	get:
		return feelings.get(FRIENDSHIP, "")
	set(to):
		if to:
			feelings[FRIENDSHIP] = to
		else:
			feelings.erase(FRIENDSHIP)


## Without a picture for the mood: the one it names instead, then the first mood.
func face(mood: String) -> Texture2D:
	var tried := []
	while mood and mood not in tried:
		if faces.get(mood):
			return faces[mood]
		tried.append(mood)
		mood = MadeLists.value(CharacterLists.MOODS, mood, "instead")
	return faces.get(CharacterLists.usual_mood(), faces.get(NORMAL))


## The figure on a day with this plan.
func figure(plan: Resource, season: String) -> Texture2D:
	if plan and bodies.get(plan.outfit):
		return bodies[plan.outfit]
	for key: String in bodies:
		if bodies[key] and season and MadeLists.value(CharacterLists.OUTFITS, key, "season") == season:
			return bodies[key]
	return body


## today: CalendarLists.about(day)
func has_birthday(today: Dictionary) -> bool:
	return birthday_day > 0 and today["season"] == birthday_season and today["season_day"] == birthday_day


func plan_for(today: Dictionary, read_value: Callable) -> Resource:
	for plan in plans:
		if plan and plan.fits(today, read_value, has_birthday(today)):
			return plan
	return null


## The item itself, then its kind, then the usual taste.
func taste(item: String) -> String:
	if gifts.has(item):
		return gifts[item]
	var thing := BagItem.read(item)
	return gifts.get(KIND + thing.kind, CharacterLists.usual_taste()) if thing and thing.kind else CharacterLists.usual_taste()


## {mood, text}: the words for this item if there are some, otherwise those for the taste, otherwise the usual ones.
func reaction(to: String, item := "", is_birthday := false) -> Dictionary:
	var best := []
	var most := -1
	for words in reactions:
		if words == null or words.text == "" or words.taste != to and not (item and words.item == item) or words.item and words.item != item or words.birthday and not is_birthday:
			continue
		var worth := (2 if words.item else 0) + (1 if words.birthday else 0)
		if worth > most:
			most = worth
			best = []
		if worth == most:
			best.append(words)
	if best:
		var said: Resource = best.pick_random() if best.size() > 1 else best[0]
		return {"mood": said.mood, "text": said.text}
	return {"mood": MadeLists.value(CharacterLists.TASTES, to, "mood"), "text": MadeLists.value(CharacterLists.TASTES, to, "words")}


static func read(key: String) -> CharacterDef:
	return MadeLists.thing_at(FOLDER + key + ".tres") as CharacterDef if key else null


static func all() -> Dictionary[String, CharacterDef]:
	var result: Dictionary[String, CharacterDef] = {}
	var found := MadeLists.things_in(FOLDER)
	for key: String in found:
		if found[key] is CharacterDef:
			result[key] = found[key]
	return result
