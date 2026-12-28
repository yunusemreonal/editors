@tool
## Button that does something for the whole game when pressed, without code: opens a scene, starts it again, ends the game,
## changes a value of the game (Values tab), saves or loads.
extends Button

enum Does { OPEN_SCENE, START_AGAIN, END_GAME, CHANGE_VALUE, SET_VALUE, SAVE_GAME, LOAD_GAME }

const Store = preload("store.gd")

@export var does := Does.OPEN_SCENE:
	set(new_value):
		does = new_value
		notify_property_list_changed()
@export_file("*.tscn") var scene := ""
## Name of the value in game/values.gd.
@export var value_name := ""
## Added to the value, or what it becomes.
@export var amount := 10.0
## Which save slot.
@export var slot := 1


func _validate_property(property: Dictionary) -> void:
	if property.name == "value_name":
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = Store.names_hint()
	var needs: Array = {"scene": [Does.OPEN_SCENE], "value_name": [Does.CHANGE_VALUE, Does.SET_VALUE], "amount": [Does.CHANGE_VALUE, Does.SET_VALUE], "slot": [Does.SAVE_GAME, Does.LOAD_GAME]}.get(property.name, [])
	if needs and does not in needs:
		property.usage = PROPERTY_USAGE_NO_EDITOR


func _ready() -> void:
	if not Engine.is_editor_hint() and not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)


func _on_pressed() -> void:
	var game := get_node_or_null("/root/Game")
	match does:
		Does.OPEN_SCENE:
			if ResourceLoader.exists(scene):
				get_tree().paused = false
				get_tree().change_scene_to_file(scene)
			else:
				push_warning("%s: no scene is chosen in the Inspector." % name)
		Does.START_AGAIN:
			get_tree().paused = false
			get_tree().reload_current_scene()
		Does.END_GAME:
			get_tree().quit()
		Does.CHANGE_VALUE, Does.SET_VALUE:
			if game and game.has_value(value_name):
				var now: Variant = game.get_value(value_name, 0)
				var to: float = amount + (now if does == Does.CHANGE_VALUE else 0.0)
				game.set_value(value_name, int(to) if now is int else to)
		Does.SAVE_GAME:
			if game:
				game.save_game(slot)
		Does.LOAD_GAME:
			if game:
				game.load_game(slot)
