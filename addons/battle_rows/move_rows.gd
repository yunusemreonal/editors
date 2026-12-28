@tool
extends RefCounted
## The rows for one move of a weapon: the page Moves has them, and the Definitions for the moves in their lists.


static func fill(screen: Control, parent: Control, one: WeaponMove) -> void:
	var sides: HFlowContainer = screen.flow(parent)
	var box: VBoxContainer = screen.side_section(sides, "Hit")
	screen.numbers_row(box, one, "damage", 0, 100, 0.05, "Damage", "×")
	screen.numbers_row(box, one, "push", 0, 100, 0.05, "Pushes back", "×")
	screen.choice_row(box, "Kind", screen.kind_picker(one, "damage_kind", "As the weapon"))
	screen.choice_row(box, "Gives", screen.effect_picker(one, "effect"))
	if one.effect:
		screen.percent_row(box, one, "effect_chance", "in")
	box = screen.side_section(sides, "Times")
	screen.numbers_row(box, one, "ready", 0, 5, 0.01, "Draws back", "s")
	screen.numbers_row(box, one, "time", 0.05, 20, 0.05, "Strikes", "×")
	screen.numbers_row(box, one, "rest", 0, 20, 0.05, "Waits", "×")
	if one.kind == WeaponMove.Kind.SHOT:
		box = screen.side_section(sides, "Shot")
		screen.numbers_row(box, one, "shots", 1, 36, 1, "Shots", "", "", true)
		if one.shots > 1:
			screen.numbers_row(box, one, "spread", 0, 360, 5, "Spread", "°", "360: in all directions")
		screen.numbers_row(box, one, "shot_speed", 20, 3000, 10, "Speed", "px/s")
		screen.numbers_row(box, one, "shot_reach", 20, 4000, 10, "Flies", "px")
		screen.numbers_row(box, one, "shot_size", 2, 80, 1, "Half width", "px")
		screen.numbers_row(box, one, "pierces", 0, 50, 1, "Goes through", "enemies")
		screen.numbers_row(box, one, "bounces", 0, 50, 1, "Bounces off", "walls")
		screen.numbers_row(box, one, "turns", 0, 720, 10, "Turns to them", "°/s", "0: flies straight")
		screen.numbers_row(box, one, "blast", 0, 500, 5, "Explodes", "px", "Hurts everybody this close to where it ends")
		screen.picture_of(box, one, "shot_picture", "The shot")
	else:
		box = screen.side_section(sides, "Shape")
		screen.numbers_row(box, one, "reach", 0.1, 20, 0.05, "Reaches", "×")
		if one.kind == WeaponMove.Kind.SWING:
			screen.numbers_row(box, one, "angle", 0.05, 10, 0.05, "Width", "×")
			screen.tick(box, one, "back", "From the other side")
		elif one.kind == WeaponMove.Kind.STAB:
			screen.numbers_row(box, one, "wide", 2, 300, 1, "Width", "px")
	box = screen.side_section(sides, "The player", false)
	screen.numbers_row(box, one, "lunge", -300, 600, 1, "Steps forward", "px", "Less than 0: jumps back")
	screen.tick(box, one, "safe", "Nothing can hurt them meanwhile")
