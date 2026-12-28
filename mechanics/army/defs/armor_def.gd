@tool
class_name ArmorDef
extends MadeThing
## An armor class: infantry, cavalry, ship... Units say how strong they are against each class.
## The file name is its key. Every file in res://mechanics/army/armor/ is in the game by itself.
## Edited on the page "Armor classes" of the Units screen.

const FOLDER := "res://mechanics/army/armor/"

@export var name := "New class"
@export var icon: Texture2D
@export var about := ""
## Place in the tables, from left to right.
@export var order := 0
