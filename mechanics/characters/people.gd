extends Node
## What the characters do and think. Reachable from any code as "People":
##     People.stop_of("mira").place     → "village/Well": where she should be now
##     People.offer("mira")             → the player chooses a gift from the bag
##     People.give("mira", "flower")    → gives it; the points and words come from the Characters screen
##     People.level("mira")             → "Friend"
## Levels, tastes and what else can be counted are in Characters > Definitions; points in res://game/values.gd.

signal gift_given(who: String, item: String, taste: String)
signal level_reached(who: String, level: String)

## Character -> gifts today
var gifts := {}
## Character -> true if already talked to today
var talked := {}

## Whose plan is being looked for; a plan that asks where its own character is would never end.
var _asked := {}


func _ready() -> void:
	Clock.day_started.connect(func(_day: int) -> void:
		_fade()
		gifts.clear()
		talked.clear())
	Talk.ended.connect(_on_talk_ended)


# --- The day ------------------------------------------------------------------


func plan_of(who: String) -> DayPlan:
	var def := CharacterDef.read(who)
	if def == null or _asked.has(who):
		return null
	_asked[who] = true
	var found: DayPlan = def.plan_for(Clock.today(), Talk.read)
	_asked.erase(who)
	return found


## "village/Well"; "" if it is nowhere.
func place_of(who: String) -> String:
	var stop := stop_of(who)
	return stop.place if stop else ""


## Key of CharacterLists.WAYS.
func way_of(who: String) -> String:
	var stop := stop_of(who)
	return "" if stop == null else stop.way if stop.way else CharacterLists.usual_way()


## Does it talk, or take gifts, where it is now? what: "talk" or "gift"
func can(who: String, what: String) -> bool:
	var stop := stop_of(who)
	var def := CharacterDef.read(who)
	return (stop == null or stop.can(what)) and not (what == "gift" and def and def.kind and not MadeLists.value(CharacterLists.KINDS, def.kind, "gifts"))


func stop_of(who: String) -> DayStop:
	var plan := plan_of(who)
	return plan.stop_at(Game.hour) if plan else null


func stop_before(who: String) -> DayStop:
	var plan := plan_of(who)
	return plan.before(Game.hour) if plan else null


## How long ago the character set out for where it is now.
func minutes_at_stop(who: String) -> float:
	var stop := stop_of(who)
	return fposmod(Game.hour - stop.at, 24.0) * 60.0 if stop else 0.0


# --- Friendship ---------------------------------------------------------------


## feeling: key of CharacterLists.FEELINGS.
func friendship(who: String, feeling := CharacterDef.FRIENDSHIP) -> int:
	var def := CharacterDef.read(who)
	return int(Game.get_value(def.feelings[feeling], 0)) if def and def.feelings.get(feeling) else 0


func add_friendship(who: String, points: int, feeling := CharacterDef.FRIENDSHIP) -> void:
	var def := CharacterDef.read(who)
	if def == null or not def.feelings.get(feeling) or points == 0:
		return
	var before := level_key(who, feeling)
	var most := roundi(CharacterLists.number_of(CharacterLists.FEELINGS, feeling, "most_value", "most", Talk.read))
	Talk.write(def.feelings[feeling], clampi(friendship(who, feeling) + points, 0, most))
	var now := level_key(who, feeling)
	if now != before and points > 0:
		level_reached.emit(who, level(who, feeling))
		if MadeLists.value(CharacterLists.LEVELS, now, "tell"):
			var name_now := TalkRunner.fill(def.name, Talk.read)
			Game.notify(name_now, CharacterLists.text("new_level", {"name": name_now, "level": level(who, feeling)}), MadeLists.value(CharacterLists.FEELINGS, feeling, "icon"))


## Name of the level reached.
func level(who: String, feeling := CharacterDef.FRIENDSHIP) -> String:
	var key := level_key(who, feeling)
	return MadeLists.title(CharacterLists.LEVELS, key) if key else ""


## Its key in CharacterLists.LEVELS.
func level_key(who: String, feeling := CharacterDef.FRIENDSHIP) -> String:
	return CharacterLists.level_at(friendship(who, feeling), feeling)


func _on_talk_ended(key: String) -> void:
	var talk: TalkDef = Talk.def_of(key)
	var def := CharacterDef.read(talk.who) if talk else null
	if def and not talked.has(talk.who):
		talked[talk.who] = true
		for feeling: String in def.feelings:
			add_friendship(talk.who, roundi(CharacterLists.number_of(CharacterLists.FEELINGS, feeling, "talk_value", "talk", Talk.read)), feeling)


## Who was not talked to yesterday.
func _fade() -> void:
	for feeling: String in MadeLists.records(CharacterLists.FEELINGS):
		var points := int(MadeLists.value(CharacterLists.FEELINGS, feeling, "fades"))
		if points:
			for who in CharacterDef.all():
				if not talked.has(who):
					add_friendship(who, points, feeling)


# --- Gifts --------------------------------------------------------------------


func can_give(who: String) -> bool:
	var more := 0
	var def := CharacterDef.read(who)
	for feeling: String in def.feelings if def else {}:
		var key := level_key(who, feeling)
		more += int(MadeLists.value(CharacterLists.LEVELS, key, "gifts")) if key else 0
	return gifts.get(who, 0) < Game.gifts_per_day + more


## Lets the player choose from the bag, gives it and shows what is said to it.
func offer(who: String) -> void:
	var def := CharacterDef.read(who)
	if def == null or Talk.running:
		return
	var name_now := TalkRunner.fill(def.name, Talk.read)
	if not can_give(who):
		Talk.say([["", "normal", CharacterLists.text("had_gift", {"name": name_now})]])
		return
	var items := []
	var answers := PackedStringArray()
	for key: String in Game.bag:
		var item := BagItem.read(key)
		if item and item.can_give and int(Game.bag[key]) > 0:
			items.append(key)
			answers.append(CharacterLists.text("one_gift", {"item": item.name, "count": int(Game.bag[key])}))
	if items.is_empty():
		Talk.say([["", "normal", CharacterLists.text("no_items", {"name": name_now})]])
		return
	answers.append(CharacterLists.text("no_gift"))
	var chosen: int = await Talk.ask(CharacterLists.text("which_gift", {"name": name_now}), answers)
	if chosen >= 0 and chosen < items.size() and give(who, items[chosen]):
		var words := def.reaction(def.taste(items[chosen]), items[chosen], def.has_birthday(Clock.today()))
		Talk.say([[who, words["mood"], words["text"]]])


func give(who: String, item: String) -> bool:
	var def := CharacterDef.read(who)
	if def == null or not can_give(who) or Talk.read(ValueList.ITEM + item) <= 0:
		return false
	var taste := def.taste(item)
	if not MadeLists.value(CharacterLists.TASTES, taste, "refuse"):
		Talk.write(ValueList.ITEM + item, Talk.read(ValueList.ITEM + item) - 1)
	gifts[who] = int(gifts.get(who, 0)) + 1
	var points := CharacterLists.number_of(CharacterLists.TASTES, taste, "value", "points", Talk.read) * (Game.gift_birthday if def.has_birthday(Clock.today()) else 1.0)
	var feeling: String = MadeLists.value(CharacterLists.TASTES, taste, "of")
	add_friendship(who, roundi(points), feeling)
	# Those close to it are pleased too, or annoyed.
	for other: String in def.relations:
		add_friendship(other, roundi(points * float(MadeLists.value(CharacterLists.RELATIONS, def.relations[other], "share")) / 100.0), feeling)
	gift_given.emit(who, item, taste)
	return true


## For the save: Game.save_game(1, {"people": People.save_data(), "talk": Talk.save_data()})
func save_data() -> Dictionary:
	return {"gifts": gifts.duplicate(), "talked": talked.duplicate()}


func load_data(data: Dictionary) -> void:
	gifts = data.get("gifts", {}).duplicate()
	talked = data.get("talked", {}).duplicate()
