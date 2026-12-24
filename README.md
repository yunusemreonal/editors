# Godot editors

Editor plugins that make building a game easier, for Godot 4.7. This folder is itself a Godot project: open it to try them all.

| Editor | Where in Godot | What it does | Folder |
| --- | --- | --- | --- |
| UI Kit | dock on the left | Ready-made interface parts, themes, icons, pixel drawing, game values. Includes the Icon Maker (Draw tab). | `addons/ui_kit` |
| Map Workshop | "Map" at the top | Province maps for strategy games. | `addons/map_workshop` |
| Machine Maker | dock | Machines, items, recipes, rooms and buildings. | `addons/machine_maker` |
| Sound Editor | "Sounds" at the top | Which sound plays when; makes simple sounds. | `addons/sound_editor` |
| Event Editor | "Events" at the top | Events with choices, conditions and results. | `addons/event_editor` |
| Tech Tree Editor | "Tech" at the top | Technologies as boxes joined by lines: cost, days, what they unlock and change. | `addons/tech_editor` |
| Unit and Battle Editor | "Units" at the top | Units with levels, costs, upkeep, strength against each armor class and terrain properties; a battlefield that fights the battle 500 times and shows who wins how often. | `addons/unit_editor` |
| Dialogue Editor | "Talks" at the top | Conversations as boxes joined by lines: answers with conditions and results, when each one comes; plays them right there with pretended values. | `addons/dialogue_editor` |
| Character Editor | "Characters" at the top | Who speaks: name, color, a face for each mood, voice. | `addons/character_editor` |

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
   | Tech Tree Editor | `addons/ui_kit`, `mechanics/research`, `mechanics/events`, `mechanics/factory/defs`, `mechanics/army` |
   | Unit and Battle Editor | the same as the Tech Tree Editor, and `addons/map_workshop` (its terrains) |
   | Dialogue Editor | `addons/ui_kit`, `addons/value_rows`, `addons/character_editor`, `mechanics/dialogue`, `mechanics/characters`, `mechanics/values` |
   | Character Editor | `addons/ui_kit`, `mechanics/characters`, `mechanics/dialogue`, `mechanics/values` |

3. In Godot: Project > Project Settings > Plugins, tick the editor.

`mechanics/events/events.gd` shows the events while the game runs. It needs the `Game` and `Sounds` autoloads and
`days_between_events` in `game/values.gd`. Its `time`, `buildings` and `player_country` nodes come from the game itself.

`mechanics/research` and `mechanics/army` hold the rules and the game windows (Research, Army) that build themselves from
the technologies and units. They need the same autoloads and the Research, Army and Battle values of `game/values.gd`.
`Battle.fight()` works out one battle; moving armies on a map is up to the game.

Conversations are files in `res://dialogue/`, characters in `res://characters/`. In the game, `Talk.with("mira")` has the
conversation that fits now and `Talk.start("mira_first")` starts a certain one; `Talk` and `Game` are autoloads.
Conditions and results use the variables of `game/values.gd`. The window is `mechanics/dialogue/talk_box.tscn`.

"Try in the game" opens `res://scenes/game.tscn`.
