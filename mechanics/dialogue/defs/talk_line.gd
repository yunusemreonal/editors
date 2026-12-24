@tool
class_name TalkLine
extends Resource
## One thing said.

## Key of the character. Empty: nobody, only the text.
@export var who := ""
@export var mood := "normal"
## {money} shows a value of the game. [b]bold[/b], [shake]...[/shake], [wave]...[/wave] and [color=red]...[/color] also work.
@export_multiline var text := ""
