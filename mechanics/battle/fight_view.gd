extends Node2D
## Shows a Fight in the game: shots, places on the floor, blasts and numbers. Put it where the enemies are.

var fight: Fight
## true: what lies on the floor; false: what is above everybody.
var is_floor := false


func _init(of: Fight, on_floor: bool) -> void:
	fight = of
	is_floor = on_floor
	z_index = -5 if on_floor else 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if is_floor:
		FightPainter.marks(self, fight, _same)
		return
	for shot in fight.shots:
		FightPainter.shot(self, shot, shot.at)
	FightPainter.sights(self, fight, _same)


func _same(at: Vector2) -> Vector2:
	return at
