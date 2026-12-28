@tool
class_name GiftWords
extends Resource
## What a character says to a gift. More than one for the same taste: one of them by chance.

## Key of CharacterLists.TASTES.
@export var taste := ""
## Only for this item. Empty: for all of this taste.
@export var item := ""
## Only on its birthday.
@export var birthday := false
@export var mood := "normal"
@export var text := ""
