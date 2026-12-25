@tool
class_name DayStop
extends Resource
## From this time on the character is at this place.

## Hour of the day; 13.5 = half past one.
@export_range(0.0, 23.99, 0.01) var at := 8.0
## Scene and name of a Place node: "village/Well".
@export var place := ""
## Shown to a player who is near: "waters the flowers".
@export var doing := ""
## Goes in there (home, a shop): not seen while there.
@export var inside := false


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
