@tool
class_name TalkLine
extends MadeThing
## One thing said.

## Key of the character. Empty: nobody, only the text.
@export var who := ""
## Key of CharacterLists.MOODS.
@export var mood := "normal"
## {money} shows a value of the game, {raining?It is wet.:It is dry.} one of two texts.
## [b]bold[/b], [shake]...[/shake], [wave]...[/wave] and [color=red]...[/color] also work.
@export_multiline var text := ""
## It is only said if all of these hold.
@export var checks: Array[ValueCheck] = []
## The words as spoken by an actor; then the voice of the character is silent.
@export var recording: AudioStream
## Heard when the line comes.
@export var sound: AudioStream
