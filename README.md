# Godot editors

Editor plugins that make building a game easier, for Godot 4.7. This folder is itself a Godot project: open it to try them all.

| Editor | Where in Godot | What it does | Folder |
| --- | --- | --- | --- |
| UI Kit | dock on the left | Ready-made interface parts, themes, icons, pixel drawing, game values. Includes the Icon Maker (Draw tab). | `addons/ui_kit` |
| Map Workshop | "Map" at the top | Province maps for strategy games. | `addons/map_workshop` |
| Machine Maker | dock | Machines, items, recipes, rooms and buildings. | `addons/machine_maker` |
| Sound Editor | "Sounds" at the top | Which sound plays when; makes simple sounds. | `addons/sound_editor` |
| Event Editor | "Events" at the top | Events with choices, conditions and results. | `addons/event_editor` |

## Using them in another game

1. Copy the folder of the editor into the `addons` folder of the game.
2. Copy what it needs, to the same place in the game:

   | Editor | Also needs |
   | --- | --- |
   | UI Kit | nothing |
   | Map Workshop | nothing |
   | Machine Maker | `addons/ui_kit`, `mechanics/factory/defs` |
   | Sound Editor | `addons/ui_kit` |
   | Event Editor | `addons/ui_kit`, `mechanics/events` |

3. In Godot: Project > Project Settings > Plugins, tick the editor.

`mechanics/events/events.gd` shows the events while the game runs. It needs the `Game` and `Sounds` autoloads and
`days_between_events` in `game/values.gd`. Its `time`, `buildings` and `player_country` nodes come from the game itself.
"Try in the game" opens `res://scenes/game.tscn`.
