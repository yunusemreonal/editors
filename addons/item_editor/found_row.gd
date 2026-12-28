@tool
extends RefCounted
## "Where it is found" of the makers: an enemy that leaves the new item behind, or a chest it lies in.

## "", "enemy:guard" or "chest:treasury:3".
var place := ""
var chance := 0.1


func rows(screen: Control, parent: Control, again: Callable) -> void:
	var row: HFlowContainer = screen.flow(parent)
	var things: Array[Dictionary] = [{"key": "", "title": "Nowhere yet", "group": ""}]
	for key: String in screen._enemies:
		things.append({"key": "enemy:" + key, "title": screen._enemies[key].name, "group": "Left behind by", "icon": screen._enemies[key].picture})
	var rooms := DungeonRoom.all()
	for room in rooms:
		var number := 0
		for i in rooms[room].things.size():
			var thing := rooms[room].things[i] as DungeonThing
			if thing and thing.does() == "chest":
				number += 1
				things.append({"key": "chest:%s:%d" % [room, i], "title": rooms[room].name + (" (%d)" % number if number > 1 else ""), "group": "In the chest of"})
	row.add_child(screen.picker(things, place, func(key: String) -> void:
		place = key
		again.call()))
	if place.begins_with("enemy:"):
		row.add_child(screen.caption("in"))
		row.add_child(screen.number_box(chance * 100.0, 1, 100, 1, func(to: float) -> void: chance = to / 100.0))
		row.add_child(screen.caption("% of the fights"))


## Puts the new one into the chest, or lets the enemy leave it behind.
func put(screen: Control, key: String) -> void:
	var parts := place.split(":")
	var file: Resource
	if parts[0] == "enemy":
		var foe: EnemyDef = screen._enemies.get(parts[1])
		if foe:
			var drop := ItemDrop.new()
			drop.item = key
			drop.chance = chance
			foe.drops.append(drop)
			file = foe
	elif parts[0] == "chest":
		var room := DungeonRoom.read(parts[1])
		if room and int(parts[2]) < room.things.size():
			var change := ValueChange.new()
			change.value = ValueList.ITEM + key
			change.amount = 1
			room.things[int(parts[2])].gives.append(change)
			file = room
	if file:
		ResourceSaver.save(file, file.resource_path)
		screen.refresh()
