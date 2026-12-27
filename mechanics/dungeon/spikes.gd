extends Node2D
## Spikes that come out of the floor and go back in. Their times are in game/values.gd.

const UP := preload("pictures/spikes_up.svg")
const SIDE := Vector2(DungeonRoom.CELL, DungeonRoom.CELL)

var _is_up := false


func _physics_process(_delta: float) -> void:
	var whole: float = Gear.value("spikes_down") + Gear.value("spikes_up")
	var now: bool = fmod(Time.get_ticks_msec() / 1000.0, maxf(whole, 0.1)) > Gear.value("spikes_down")
	if now != _is_up:
		_is_up = now
		queue_redraw()
	if not _is_up:
		return
	for hero: Node2D in get_tree().get_nodes_in_group("player"):
		var far := (hero.global_position - global_position).abs()
		if maxf(far.x, far.y) < SIDE.x / 2.0:
			hero.hurt(Gear.value("spike_damage"))


func _draw() -> void:
	if _is_up:
		draw_texture_rect(UP, Rect2(-SIDE / 2.0, SIDE), false)
