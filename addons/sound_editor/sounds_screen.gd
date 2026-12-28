@tool
extends "res://addons/ui_kit/tabbed_screen.gd"
## The "Sounds" screen: the moments of the game, and pages that make, cut and balance sounds.

const Ear = preload("ear.gd")
const SoundPage = preload("sound_page.gd")
const MakerPage = preload("maker_page.gd")
const TunePage = preload("tune_page.gd")
const CutPage = preload("cut_page.gd")
const MixerPage = preload("mixer_page.gd")

var ear := Ear.new()
var sound := SoundPage.new()
var maker := MakerPage.new()
var tune := TunePage.new()
var cut := CutPage.new()
var mixer := MixerPage.new()


func _init() -> void:
	super()
	add_child(ear)
	add_page("Sounds", sound)
	add_page("Sound Maker", maker)
	add_page("Tune Maker", tune)
	add_page("Cut a file", cut)
	add_page("Mixer", mixer)
	for page: Screen in pages:
		page.ear = ear
	sound.edit_file = edit_file
	for page: Screen in [maker, tune, cut, mixer]:
		page.open = open


## Shows a moment in its form.
func open(key: String) -> void:
	show_page(sound)
	sound.open_thing(key)


## Opens a file in the page it was made with; a recorded one is cut. "" makes a new sound for the moment.
func edit_file(file: AudioStream, moment: String, music: bool) -> void:
	var page: Screen = tune if music else maker
	if file:
		page = tune if file.has_meta("tune_maker") else maker if file.has_meta("sound_maker") else cut
	page.take(file, moment)
	show_page(page)


func show_now() -> void:
	ear.stop()
	super()
