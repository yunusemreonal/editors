@tool
class_name DayStop
extends MadeThing
## From this time on the character is at this place.

## Hour of the day; 13.5 = half past one.
@export_range(0.0, 23.99, 0.01) var at := 8.0
## Scene and name of a Place node: "village/Well".
@export var place := ""
## Shown to a player who is near: "waters the flowers".
@export var doing := ""
## Key of CharacterLists.WAYS. Empty: the first one.
@export var way := ""
## Which way it looks there.
@export_enum("As it came", "Left", "Right", "At the player") var looks := 0
## How fast it walks there.
@export_range(10.0, 500.0, 5.0, "suffix:%") var pace := 100.0

## Goes in there (home, a shop): not seen while there.
var inside: bool:
	get:
		return not can("seen")
	set(on):
		if on != inside:
			way = _way_with(not on)


## "seen", "talk", "gift"
func can(what: String) -> bool:
	return MadeLists.value(CharacterLists.WAYS, way if way else CharacterLists.usual_way(), what)


func wander() -> float:
	return MadeLists.value(CharacterLists.WAYS, way, "wander") if way else 0.0


## The words shown to a player who is near.
func words() -> String:
	return doing if doing else str(MadeLists.value(CharacterLists.WAYS, way, "doing")) if way else ""


static func _way_with(seen: bool) -> String:
	for key: String in MadeLists.records(CharacterLists.WAYS):
		if MadeLists.value(CharacterLists.WAYS, key, "seen") == seen:
			return key
	return ""


static func time_text(hour: float) -> String:
	var minutes := posmod(roundi(hour * 60.0), 1440)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


## "8", "8:30", "0830", "13.45" → hour; -1 if it is no time.
static func read_time(text: String) -> float:
	var plain := text.strip_edges().replace(".", ":").replace(" ", "")
	if not plain.contains(":") and plain.length() > 2:
		plain = plain.left(-2) + ":" + plain.right(2)
	var parts := plain.split(":")
	if parts.size() > 2 or not parts[0].is_valid_int() or parts.size() == 2 and not parts[1].is_valid_int():
		return -1.0
	var minutes := int(parts[0]) * 60 + (int(parts[1]) if parts.size() == 2 else 0)
	return minutes / 60.0 if minutes >= 0 and minutes < 1440 and (parts.size() == 1 or int(parts[1]) < 60) else -1.0
