@tool
class_name EventEffect
extends Resource
## One result of a choice: a value changes, for good or for some days.

enum Action { ADD, MULTIPLY, SET }

## A variable in res://game/values.gd ("money"), or a thing of a group: "item:wood" (from / to the storages), "tech:schools"
## (Events > Definitions > What events can reach).
@export var value := "money"
@export var action := Action.ADD
@export var amount := 0.0
## Between amount and this, by chance; only if random is on.
@export var most := 0.0
@export var random := false
## The amount counts once for every one of these: "building:factory". Empty: once.
@export var per := ""
## Not a price: it takes what there is, never more, so the choice can always be picked.
@export var loss := false
## It happens only this often.
@export_range(0.0, 100.0, 1.0) var chance := 100.0
## 0: for good. Otherwise it is undone after this many days.
@export_range(0, 365, 1, "or_greater") var days := 0


## The amount this time. read: func(value) -> float
func roll(read: Callable) -> float:
	var now := randf_range(minf(amount, most), maxf(amount, most)) if random else amount
	return now * read.call(per) if per else now


## How much it can cost at most; 0 if it costs nothing.
func cost(read: Callable) -> float:
	if action != Action.ADD or chance <= 0.0 or loss:
		return 0.0
	var worst := minf(amount, most) if random else amount
	return maxf(-worst * (read.call(per) if per else 1.0), 0.0)
