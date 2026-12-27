@tool
class_name ItemDrop
extends Resource
## An item an enemy may leave behind.

## Key of the item: res://items/iron_sword.tres -> "iron_sword"
@export var item := ""
@export_range(0.0, 1.0, 0.01) var chance := 0.1
