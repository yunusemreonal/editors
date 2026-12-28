# Godot editors

Editor plugins that make building a game easier, for Godot 4.7. This folder is itself a Godot project: open it to try them all.

**Nothing in them is fixed.** Every editor has a **Definitions...** button: its lists (kinds, ranks, damage, seasons, locks, sounds...), the rows
of its forms, fields of your own, its numbers and words can be changed, added and taken out there. Ready-made packs are on the page
Templates, and a whole set of definitions can be kept as a template of your own. What you change is written to `res://definitions/`.

| Editor | Where in Godot | What it does | Folder |
| --- | --- | --- | --- |
| UI Kit | dock on the left | Ready-made interface parts, themes, icons, pixel drawing, game values. Includes the Icon Maker (Draw tab). | `addons/ui_kit` |
| Map Workshop | "Map" at the top | Province maps for strategy games. | `addons/map_workshop` |
| Machine Maker | "Machines" at the top | Machines, items, recipes, rooms and buildings, and the production chain: what is made from what, how much a day. | `addons/machine_maker` |
| Sound Editor | "Sounds" at the top | Which sound plays when; makes sounds and tunes, cuts files, mixes channels. | `addons/sound_editor` |
| Event Editor | "Events" at the top | Events with choices, conditions and results; a map of the stories and a calendar. | `addons/event_editor` |
| Tech Tree Editor | "Tech" at the top | Technologies as boxes joined by lines: cost, days, what they unlock and change. | `addons/tech_editor` |
| Unit and Battle Editor | "Units" at the top | Units with levels, costs, upkeep, strength against each armor class and terrain properties; a battlefield that fights the battle 500 times and shows who wins how often. | `addons/unit_editor` |
| Dialogue Editor | "Talks" at the top | Conversations as boxes joined by lines: answers with conditions and results, when each one comes; plays them right there with pretended values. | `addons/dialogue_editor` |
| Character Editor | "Characters" at the top | Name, color, a face for each mood, voice; where they are at which hour, on a map of the scene; seasons, birthdays, relations; what they think of each gift; levels of friendship and what they open. | `addons/character_editor` |
| Dungeon Editor | "Dungeon" at the top | Draws rooms (enemies in waves, chests, traps, switches and gates, cracked walls) and joins them to dungeons, by hand or at random; finds rooms and keys nobody can reach and shows how hard each room is. | `addons/dungeon_editor` |
| Enemy Editor | "Enemies" at the top | Health, movement, shield and weak spots of each enemy; attacks with their times and shapes to drag; phases of a boss; powers ("when it is hit: calls two slimes"); a fight against it right there, and many at once to see how often a player wins; what it leaves behind. | `addons/enemy_editor` |
| Item Editor | "Items" at the top | Weapons, armor, potions, food, tools and everything else in the bag, compared with what is worn now and against every enemy. See below. | `addons/item_editor` |

### Item Editor

- **New weapon...** makes a whole weapon out of a few wishes: one of 13 kinds, how strong it is next to the other weapons, quick or heavy, its damage and what else it does. It strikes before it exists; name, price, moves and pictures are made for you. "Surprise me" makes one by chance.
- **New other item...** does the same for armor, rings, potions, bombs, food...
- **Weapon Shapes**: draw the parts of weapons yourself, by dragging points; the ready-made ones can be changed, too.
- **Definitions...**: places to wear, kinds of items, how rare they are, kinds of weapons, materials, prices, the words of the bag. The page
  Templates has packs with guns, fists and whips, shields, belts and capes, food and scrolls, Epic and Mythic.
- **Picture** draws the weapon from parts: head, guard, grip, materials, light.
- **Moves**: strikes one after the other, on a bar of times, with shapes to drag. **All moves...** shows ready-made ones, those you kept (`res://moves/`) and those of your other weapons.
- **Make a series...** makes several items out of one: stronger and stronger, or one of each kind of damage.
- **Powers, Levels**: what happens on a hit or a kill, improvements to pay for, properties by chance.
- **All items**: a table that can be edited like a spreadsheet, and a **map of weapons**: damage against price. Drag a weapon to change it.
- **Effects** and **Sets** have their own tabs: burning, frozen, haste...; bonuses for wearing several pieces.

## Using them in another game

1. Copy the folder of the editor into the `addons` folder of the game.
2. Copy what it needs, to the same place in the game:

   | Editor | Also needs |
   | --- | --- |
   | UI Kit | nothing |
   | Map Workshop | nothing |
   | Sound Editor | `addons/ui_kit` |
   | Machine Maker | `addons/ui_kit`, `mechanics/factory` |
   | Event Editor | `addons/ui_kit`, `addons/sound_editor`, `mechanics/events`, `mechanics/research`, `mechanics/factory` |
   | Tech Tree Editor | the same as the Event Editor, and `mechanics/army` |
   | Unit and Battle Editor | the same as the Tech Tree Editor, and `addons/map_workshop` (its terrains) |
   | Character Editor | `addons/ui_kit`, `addons/value_rows`, `mechanics/characters`, `mechanics/dialogue`, `mechanics/values`, `mechanics/time`, and `bag_item.gd` and `item_lists.gd` from `mechanics/items` |
   | Dialogue Editor | the same, and `addons/character_editor` |
   | Dungeon Editor | `addons/ui_kit`, `addons/sound_editor`, `addons/value_rows`, `addons/battle_rows`, `mechanics/battle`, `mechanics/dungeon`, `mechanics/enemies`, `mechanics/hero`, `mechanics/values`, `mechanics/items` |
   | Enemy Editor | the same as the Dungeon Editor |
   | Item Editor | the same as the Dungeon Editor |

   The `Sounds` autoload is `addons/sound_editor/sound_player.gd`; the values of the game are in `game/values.gd`.

3. In Godot: Project > Project Settings > Plugins, tick the editor.

`mechanics/events/events.gd` shows the events while the game runs. It needs the `Game` and `Sounds` autoloads and
`days_between_events` in `game/values.gd`. Its `time`, `buildings` and `player_country` nodes come from the game itself.

`mechanics/research` and `mechanics/army` hold the rules and the game windows (Research, Army) that build themselves from
the technologies and units. They need the same autoloads and the Research, Army and Battle values of `game/values.gd`.
`Battle.fight()` works out one battle; moving armies on a map is up to the game.

Conversations are files in `res://dialogue/`, characters in `res://characters/`. In the game, `Talk.with("mira")` has the
conversation that fits now and `Talk.start("mira_first")` starts a certain one; `Talk` and `Game` are autoloads.
Conditions and results use the variables of `game/values.gd`. The window is `mechanics/dialogue/talk_box.tscn`.

Characters walk around in a scene that has `Place` nodes (a name, and where to stand) and one `Villagers` node; the player
is in the group "player". Autoloads: `Talk`, `Clock` (`mechanics/time/clock.gd`) and `People`
(`mechanics/characters/people.gd`), in this order after `Game`. `People.offer("mira")` lets the player choose a gift,
`Clock.sleep()` goes to the next morning. They need the Bag, Time and Friendship values of `game/values.gd`. Items are files
in `res://items/`.

Rooms are files in `res://rooms/`, dungeons in `res://dungeons/`, enemies in `res://enemies/`, effects in `res://effects/`, sets in
`res://sets/`. A top-down scene with a
`Dungeon` node (`mechanics/dungeon/dungeon.gd`) and `mechanics/hero/hero.tscn` plays them. They need the Player, Sword, Dodge
and Dungeon values of `game/values.gd` and the `Game`, `Gear` (`mechanics/items/gear.gd`, right after `Game`) and `Sounds`
autoloads.

`Gear.value("sword_damage")` is a value with everything the player wears and drank; `Game.sword_damage` is the one without.
`Gear.give("iron_sword")`, `Gear.wear("iron_sword")` and `Gear.use("healing_potion")` do the rest. The window for the bag is
`mechanics/items/bag_window.gd`: add `preload("res://mechanics/items/bag_window.gd").new()` to a CanvasLayer. It needs the Bag values of `game/values.gd`; the
places to wear things, the rarities and the kinds of damage are in Items > Definitions. `Game.more_places["Ring"] = 1` gives the player one more place.

"Try in the game" opens `res://scenes/game.tscn`; the buttons of Talks, Characters, Dungeon, Enemies and Items open the main scene.
