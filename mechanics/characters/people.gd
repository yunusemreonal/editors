extends Node
## What the characters do and think. Reachable from any code as "People":
##     People.stop_of("mira").place     → "village/Well": where she should be now
##     People.offer("mira")             → the player chooses a gift from the bag
##     People.give("mira", "flower")    → gives it; the points and words come from the Characters screen
##     People.level("mira")             → "Friend"
## How much a gift or a talk is worth, and the levels, are in res://game/values.gd.

signal gift_given(who: String, item: String, taste: CharacterDef.Taste)
signal level_reached(who: String, level: String)

## Character -> gifts today
var gifts := {}
## Character -> true if already talked to today
var talked := {}


func _ready() -> void:
	Clock.day_started.connect(func(_day: int) -> void:
		gifts.clear()
		talked.clear())
	Talk.ended.connect(_on_talk_ended)


# --- The day ------------------------------------------------------------------


func plan_of(who: String) -> DayPlan:
	var def := CharacterDef.read(who)
	return def.plan_for(Clock.weekday(), Talk.read) if def else null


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


func friendship(who: String) -> int:
	var def := CharacterDef.read(who)
	return int(Game.get_value(def.friendship, 0)) if def and def.friendship else 0


func add_friendship(who: String, points: int) -> void:
	var def := CharacterDef.read(who)
	if def == null or def.friendship == "" or points == 0:
		return
	var before := level(who)
	Talk.write(def.friendship, clampi(friendship(who) + points, 0, Game.friendship_max))
	if level(who) != before and points > 0:
		level_reached.emit(who, level(who))
		Game.notify(TalkRunner.fill(def.name, Talk.read), level(who), "heart")


## Name of the level reached.
func level(who: String) -> String:
	return CharacterDef.level_name(friendship(who), Game.friendship_levels)


func _on_talk_ended(key: String) -> void:
	var def: TalkDef = Talk.def_of(key)
	if def and def.who and not talked.has(def.who):
		talked[def.who] = true
		add_friendship(def.who, Game.friendship_for_talking)


# --- Gifts --------------------------------------------------------------------


func can_give(who: String) -> bool:
	return gifts.get(who, 0) < Game.gifts_per_day


## Lets the player choose from the bag, gives it and shows what is said to it.
func offer(who: String) -> void:
	var def := CharacterDef.read(who)
	if def == null or Talk.running:
		return
	var name_now := TalkRunner.fill(def.name, Talk.read)
	if not can_give(who):
		Talk.say([["", "normal", "%s has already had a gift today." % name_now]])
		return
	var items := []
	var answers := PackedStringArray()
	for key: String in Game.bag:
		var item := BagItem.read(key)
		if item and int(Game.bag[key]) > 0:
			items.append(key)
			answers.append("%s  (%d)" % [item.name, int(Game.bag[key])])
	if items.is_empty():
		Talk.say([["", "normal", "You have nothing to give."]])
		return
	answers.append("Nothing")
	var chosen: int = await Talk.ask("What do you give to %s?" % name_now, answers)
	if chosen >= 0 and chosen < items.size() and give(who, items[chosen]):
		var words: TalkLine = def.reaction(def.taste(items[chosen]))
		Talk.say([[who, words.mood, words.text]])


func give(who: String, item: String) -> bool:
	var def := CharacterDef.read(who)
	if def == null or not can_give(who) or Talk.read(ValueList.ITEM + item) <= 0:
		return false
	Talk.write(ValueList.ITEM + item, Talk.read(ValueList.ITEM + item) - 1)
	gifts[who] = gifts.get(who, 0) + 1
	var taste := def.taste(item)
	add_friendship(who, [Game.gift_loved, Game.gift_liked, Game.gift_neutral, Game.gift_disliked][taste])
	gift_given.emit(who, item, taste)
	return true


## For the save: Game.save_game(1, {"people": People.save_data(), "talk": Talk.save_data()})
func save_data() -> Dictionary:
	return {"gifts": gifts.duplicate(), "talked": talked.duplicate()}


func load_data(data: Dictionary) -> void:
	gifts = data.get("gifts", {}).duplicate()
	talked = data.get("talked", {}).duplicate()
