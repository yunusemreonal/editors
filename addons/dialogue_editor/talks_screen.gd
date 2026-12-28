@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Talks" screen: the conversations, all words of the game, and a page that makes conversations.

const TalkPage = preload("talk_page.gd")
const LinesPage = preload("lines_page.gd")
const MakerPage = preload("maker_page.gd")

var talks := TalkPage.new()
var words := LinesPage.new()
var maker := MakerPage.new()


func _init() -> void:
	super()
	add_page("Conversations", talks)
	add_page("All words", words)
	add_page("Talk Maker", maker)
	talks.open_maker = show_page.bind(maker)
	words.open = open
	maker.open = open


## Shows a conversation, and one of its boxes.
func open(key: String, box := "") -> void:
	show_page(talks)
	talks.select(key)
	if box:
		talks.go_to(box)
