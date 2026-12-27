@tool
class_name ItemLevel
extends Resource
## One improvement of an item: what it costs and what gets better. "Iron Sword +2" has the first two.

@export_range(0, 100000, 1, "or_greater") var price := 50
## It also takes this item (key of a file in res://items/), this many times.
@export var item := ""
@export_range(1, 99, 1, "or_greater") var count := 1
## Added to what the item changes already.
@export var changes: Array[ValueChange] = []
