@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Enemies" screen: the enemies, all of them compared, a page that makes new ones, and one that draws them.

const EnemyPage = preload("enemy_page.gd")
const ComparePage = preload("compare_page.gd")
const MakerPage = preload("maker_page.gd")
const FigurePage = preload("figure_page.gd")

var enemies := EnemyPage.new()
var compare := ComparePage.new()
var maker := MakerPage.new()
var figures := FigurePage.new()


func _init() -> void:
	super()
	add_page("Enemies", enemies)
	add_page("Compare", compare)
	add_page("Enemy Maker", maker)
	add_page("Figures", figures)
	enemies.open_maker = _on_maker
	enemies.open_figure = _on_figure
	compare.open = open_enemy
	maker.open = open_enemy
	maker.open_figure = _on_new_figure
	figures.open = open_enemy
	figures.take = _on_taken


## Shows an enemy in its form; also called by the Dungeon screen.
func open_enemy(key: String) -> void:
	show_page(enemies)
	enemies.open_thing(key)


func _on_maker(from: String) -> void:
	maker.base = from
	show_page(maker)


func _on_figure(key: String) -> void:
	figures.wanted_by = key
	show_page(figures)


func _on_new_figure(figure: Dictionary) -> void:
	figures.for_maker = true
	figures.show_figure(figure)
	show_page(figures)


## A figure drawn for the Enemy Maker goes back there.
func _on_taken(figure: Dictionary) -> void:
	maker.set_figure(figure)
	show_page(maker)
