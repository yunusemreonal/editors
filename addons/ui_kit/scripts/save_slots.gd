## Save slots. The Save and Load buttons of each slot use the Game store (Game.save_game / Game.load_game).
## To save your own data as well: extra_data = func() -> Dictionary: return {"turn": turn}
## and read it back in the loaded signal.
extends VBoxContainer

signal saved(slot: int)
signal loaded(slot: int, extra: Variant)

## Function that returns the game's own data when saving (optional).
var extra_data := Callable()


func _ready() -> void:
	var index := 1
	for row in get_children():
		var save := row.find_child("Save", true, false) as BaseButton
		var load_button := row.find_child("Load", true, false) as BaseButton
		if save:
			save.pressed.connect(save_slot.bind(index))
		if load_button:
			load_button.pressed.connect(load_slot.bind(index))
		index += 1
	refresh()
	visibility_changed.connect(refresh)


func _store() -> Node:
	return get_node_or_null("/root/Game")


func save_slot(slot: int) -> void:
	var store := _store()
	if store == null:
		return
	store.save_game(slot, extra_data.call() if extra_data.is_valid() else {})
	refresh()
	saved.emit(slot)
	store.notify("Saved", "Slot %d" % slot, "save", 2.0)


func load_slot(slot: int) -> void:
	var store := _store()
	if store == null:
		return
	var extra: Variant = store.load_game(slot)
	if extra != null:
		loaded.emit(slot, extra)


## Updates the dates and Load buttons of the slots.
func refresh() -> void:
	var store := _store()
	var index := 1
	for row in get_children():
		var when := "" if store == null else str(store.save_time(index))
		var stamp := row.find_child("Time", true, false) as Label
		if stamp:
			stamp.text = when.replace("T", "  ") if when else "Empty"
		var load_button := row.find_child("Load", true, false) as BaseButton
		if load_button:
			load_button.disabled = when == ""
		index += 1
