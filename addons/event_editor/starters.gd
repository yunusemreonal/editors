@tool
## Ready-made kinds, words and events, made in one click.

const Values = preload("res://mechanics/events/event_values.gd")
const KINDS := {
	"offer": {"name": "Offer", "color": Color("#c9a13c"), "icon": "res://addons/ui_kit/icons/money.svg"},
	"disaster": {"name": "Disaster", "color": Color("#b0503c"), "icon": "res://addons/ui_kit/icons/alert.svg", "between": 20},
	"people": {"name": "People", "color": Color("#5b87b8"), "icon": "res://addons/ui_kit/icons/people.svg"},
	"weather": {"name": "Weather", "color": Color("#6c9a4f"), "icon": "res://addons/ui_kit/icons/tree.svg", "look": "message"},
	"letter": {"name": "Letter", "color": Color("#8d7bb0"), "icon": "res://addons/ui_kit/icons/letter.svg", "look": "side"},
}
const WORDS := {
	"person": {"name": "Somebody", "list": "Anna\nHeinrich\nMaria\nOtto\nLouise\nKarl\nSophie\nFriedrich"},
	"town": {"name": "A town", "list": "Oldenburg\nRiverford\nStonebridge\nNorthgate\nMillbrook"},
	"rival": {"name": "The rival", "list": "Baron Kessel\nCountess Varga\nMister Thorne", "keep": true},
}
## Packs: which kinds, words and things to remember they need, and the events.
## Event: name, text, picture, and what differs from a new event. Changes: [value, action, amount, days, chance, for each, only what there is].
## Values the game does not have are left out.
const PACKS := {
	"Weather and seasons": {"note": "Short messages through the year; the game goes on.", "kinds": ["weather"], "words": ["town"], "events": {
		"hard_winter": {"name": "Hard winter", "text": "Snow up to the windows in {town}. Trains are slow.", "picture": "clock", "months": [12, 1, 2], "every_days": 40, "rest": 200, "effects": [["days_per_province", 1, 1.3, 20]]},
		"good_harvest": {"name": "Good harvest", "text": "The barns of {town} are full, and so are the markets.", "picture": "wheat", "months": [8, 9], "every_days": 25, "rest": 200, "effects": [["daily_income", 0, 4, 30]]},
		"spring_flood": {"name": "Spring flood", "text": "The river is over its banks. Half of the workers carry sandbags.", "picture": "alert", "months": [3, 4], "every_days": 50, "rest": 200, "effects": [["work_speed", 1, 0.7, 8]]},
		"warm_summer": {"name": "Warm summer", "text": "Long evenings, good spirits.", "picture": "tree", "months": [6, 7], "every_days": 40, "rest": 200, "effects": [["work_speed", 1, 1.1, 15]]},
	}},
	"Letters": {"note": "They wait at the side and answer themselves after some days.", "kinds": ["letter"], "words": ["person", "town"], "events": {
		"letter_school": {"name": "A letter from {person}", "text": "\"The school of {town} needs a new roof before winter.\"", "picture": "letter", "answer_days": 10, "answer": 1, "rest": 120, "choices": [
			{"text": "Pay for the roof", "effects": [["money", 0, -40], ["research_speed", 1, 1.1, 60]]}, {"text": "No money for that"}]},
		"letter_bank": {"name": "A letter from the bank", "text": "\"We could lend you something. You would hardly notice paying it back.\"", "picture": "letter", "answer_days": 15, "answer": 1, "rest": 200, "choices": [
			{"text": "Take the loan", "effects": [["money", 0, 200], ["daily_income", 0, -3, 90]]}, {"text": "Throw it away"}]},
		"letter_fan": {"name": "A letter from {person}", "text": "\"I named my dog after your country. Keep going!\"", "picture": "heart", "answer_days": 5, "rest": 300, "choices": [{"text": "Sweet"}]},
	}},
	"Luck and gambles": {"note": "Choices that can end in different ways.", "kinds": ["offer"], "words": ["person"], "events": {
		"lottery": {"name": "The great lottery", "text": "{person} sells the last tickets on the market square.", "picture": "star", "every_days": 80, "choices": [
			{"text": "Buy a ticket", "effects": [["money", 0, -20]], "outcomes": [[8.0, "Nothing. Next time, surely.", []], [2.0, "A small prize!", [["money", 0, 60]]], [0.5, "The grand prize! The whole street is dancing.", [["money", 0, 500]]]]}, {"text": "Walk on"}]},
		"treasure_map": {"name": "An old map", "text": "A cross, a hill, and the words \"dig here\".", "picture": "map", "once": true, "choices": [
			{"text": "Send people to dig", "effects": [["money", 0, -50]], "outcomes": [[1.0, "Only an old boot.", []], [1.0, "A chest full of silver!", [["money", 0, 250]]]]},
			{"text": "Sell the map", "effects": [["money", 0, 15]]}]},
		"race": {"name": "The big race", "text": "Which horse will it be?", "picture": "flag", "rest": 90, "choices": [
			{"text": "The quick one", "effects": [["money", 0, -30]], "outcomes": [[3.0, "Second place. So close.", []], [2.0, "It wins!", [["money", 0, 70]]]]},
			{"text": "The old one", "effects": [["money", 0, -30]], "outcomes": [[9.0, "It stops to eat grass.", []], [1.0, "Nobody can believe it. It wins!", [["money", 0, 320]]]]}, {"text": "Only watch"}]},
	}},
	"The rival": {"note": "A story in five events. It remembers how you treated them.", "kinds": ["people"], "words": ["rival"], "marks": {"rival_anger": {"name": "Anger of the rival", "low": 0.0, "high": 10.0}}, "events": {
		"rival_arrives": {"name": "A visitor", "text": "{rival} comes to look at your workshops, and does not seem to like what is there.", "picture": "crown", "once": true, "first_day": 20, "every_days": 20, "choices": [
			{"text": "Show everything proudly", "effects": [["mark:rival_anger", 0, 2]], "result": "\"We will see each other again,\" says {rival}."},
			{"text": "Invite them to dinner", "effects": [["money", 0, -25], ["mark:rival_anger", 0, -1]], "result": "It was a nice evening, after all."}, {"text": "Close the gates", "effects": [["mark:rival_anger", 0, 3]]}]},
		"rival_prices": {"name": "Lower prices", "text": "{rival} sells everything for half the price.", "picture": "money", "when": 4, "conditions": [["mark:rival_anger", 0, 2]], "once": true, "first_day": 50, "choices": [
			{"text": "Sell for even less", "effects": [["daily_income", 0, -4, 30, 100, "", true], ["mark:rival_anger", 0, 2]]}, {"text": "Wait until it is over", "effects": [["daily_income", 0, -2, 30, 100, "", true]]}]},
		"rival_sabotage": {"name": "Broken machines", "text": "In the night somebody was in the halls. A button with the arms of {rival} lies on the floor.", "picture": "gear", "when": 4, "conditions": [["mark:rival_anger", 0, 5]], "once": true, "first_day": 80, "effects": [["work_speed", 1, 0.5, 10]], "choices": [
			{"text": "Go to court", "effects": [["money", 0, -60]], "next": ["rival_court", 20]}, {"text": "Say nothing"}]},
		"rival_court": {"name": "The judgment", "text": "The hall is full. {rival} looks at the ceiling.", "picture": "scales", "when": 2, "choices": [
			{"text": "Listen to the judge", "outcomes": [[2.0, "Guilty! {rival} has to pay.", [["money", 0, 250], ["mark:rival_anger", 2, 0]]], [1.0, "Not enough proof.", []]]}]},
		"rival_friend": {"name": "An unexpected gift", "text": "{rival} sends a basket of apples and a proposal to work together.", "picture": "heart", "once": true, "first_day": 90, "every_days": 30, "conditions": [["mark:rival_anger", 1, 0]], "choices": [
			{"text": "Work together", "effects": [["daily_income", 0, 5]]}, {"text": "Only keep the apples"}]},
	}},
	"Trouble at work": {"note": "Disasters and demands that grow with your country.", "kinds": ["disaster", "people"], "words": ["person"], "events": {
		"accident": {"name": "An accident", "text": "{person} was hurt at a machine. The others stand around and look at you.", "picture": "alert", "kind": "disaster", "every_days": 90, "first_day": 30, "conditions": [["building:workshop", 0, 1]], "choices": [
			{"text": "Pay the doctor and safer machines", "effects": [["money", 0, -15, 0, 100, "building:workshop"]]}, {"text": "Back to work!", "effects": [["work_speed", 1, 0.8, 15]]}]},
		"higher_wages": {"name": "Higher wages", "text": "\"Bread costs more, and we get the same,\" says {person}.", "picture": "people", "kind": "people", "every_days": 100, "first_day": 40, "rest": 150, "choices": [
			{"text": "They get more", "effects": [["daily_income", 0, -2], ["work_speed", 1, 1.05]]}, {"text": "Promise it for later", "next": ["wages_again", 45]}, {"text": "No", "effects": [["work_speed", 1, 0.85, 20]]}]},
		"wages_again": {"name": "The promise", "text": "They did not forget what you promised.", "picture": "people", "kind": "people", "when": 2, "choices": [
			{"text": "A promise is a promise", "effects": [["daily_income", 0, -2]]}, {"text": "Which promise?", "effects": [["work_speed", 1, 0.6, 20]]}]},
		"machine_breaks": {"name": "A cracked wheel", "text": "The biggest wheel has a crack from top to bottom.", "picture": "gear", "kind": "disaster", "every_days": 110, "first_day": 30, "choices": [
			{"text": "A new one", "effects": [["money", 0, -60]]}, {"text": "Tie it with rope", "outcomes": [[1.0, "It holds.", []], [1.0, "It does not hold.", [["work_speed", 1, 0.5, 12]]]]}]},
	}},
}


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"title": "Five kinds", "note": "Offers, disasters, people, weather, letters, each with a color, a picture and a look.", "lists": {"event_kinds": KINDS}},
		{"title": "Names for texts", "note": "{person}, {town} and {rival} become a name. The rival keeps the same one for the whole game.", "lists": {"event_words": WORDS}},
	]
	for title: String in PACKS:
		var pack: Dictionary = PACKS[title]
		result.append({"title": title, "note": "%s\n%s" % [pack["note"], ", ".join(PackedStringArray(pack["events"].values().map(func(event: Dictionary) -> String: return event["name"])))],
			"lists": {"event_kinds": _some(KINDS, pack["kinds"]), "event_words": _some(WORDS, pack["words"]), "event_marks": pack.get("marks", {})}, "make": make.bind(title)})
	return result


static func _some(from: Dictionary, keys: Array) -> Dictionary:
	var result := {}
	for key: String in keys:
		result[key] = from[key]
	return result


## Writes the events of a pack; returns how many are new.
static func make(title: String) -> int:
	var pack: Dictionary = PACKS[title]
	var count := 0
	DirAccess.make_dir_recursive_absolute(EventDef.FOLDER)
	for key: String in pack["events"]:
		var path := EventDef.FOLDER + key + ".tres"
		if FileAccess.file_exists(path):
			continue
		var made := _event(pack["events"][key], pack["kinds"][0])
		ResourceSaver.save(made, path)
		made.take_over_path(path)
		count += 1
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	return count


static func _event(from: Dictionary, kind: String) -> EventDef:
	var made := EventDef.new()
	made.kind = kind
	for property: String in from:
		match property:
			"picture":
				var picture := "res://addons/ui_kit/icons/%s.svg" % from["picture"]
				made.picture = load(picture) if ResourceLoader.exists(picture) else null
			"effects":
				made.effects.assign(_effects(from["effects"]))
			"months":
				made.months.assign(from["months"])
			"conditions":
				for each: Array in from["conditions"]:
					if Values.exists(each[0]):
						var condition := EventCondition.new()
						condition.value = each[0]
						condition.compare = each[1]
						condition.amount = each[2]
						made.conditions.append(condition)
			"choices":
				for each: Dictionary in from["choices"]:
					made.choices.append(_choice(each))
			_:
				made.set(property, from[property])
	return made


static func _choice(from: Dictionary) -> EventChoice:
	var made := EventChoice.new()
	made.text = from["text"]
	made.result = from.get("result", "")
	made.effects.assign(_effects(from.get("effects", [])))
	made.next_event = from.get("next", [""])[0]
	made.next_days = from["next"][1] if from.has("next") else 10
	for each: Array in from.get("outcomes", []):
		var outcome := EventOutcome.new()
		outcome.weight = each[0]
		outcome.result = each[1]
		outcome.effects.assign(_effects(each[2]))
		made.outcomes.append(outcome)
	return made


static func _effects(from: Array) -> Array[EventEffect]:
	var result: Array[EventEffect] = []
	for each: Array in from:
		if not Values.exists(each[0]):
			continue
		var made := EventEffect.new()
		made.value = each[0]
		made.action = each[1]
		made.amount = each[2]
		made.days = each[3] if each.size() > 3 else 0
		made.chance = each[4] if each.size() > 4 else 100.0
		made.per = each[5] if each.size() > 5 and Values.exists(each[5]) else ""
		made.loss = each.size() > 6 and each[6]
		result.append(made)
	return result
