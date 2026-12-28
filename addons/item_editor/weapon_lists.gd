@tool
extends RefCounted
## Lists behind the New weapon page, the Picture page and the ready-made moves. They are only the beginning:
## change, add and delete in Items > Definitions.

const SWING := WeaponMove.Kind.SWING
const STAB := WeaponMove.Kind.STAB
const SPIN := WeaponMove.Kind.SPIN
const SHOT := WeaponMove.Kind.SHOT

const LAYERS := {"head": "Heads", "guard": "Guards", "pommel": "Ends of grips", "mark": "On the head", "light": "Lights"}

const KINDS := {
	"file": "weapon_kinds", "title": "Weapon kinds", "least": 1,
	"about": "What the New weapon page can make. \"Keep as a kind...\" below any weapon adds one with the moves and the look of that weapon.",
	"first": {
		"Sword": {"name": "Sword", "about": "Good at everything.", "family": "Blade", "magic": false, "heads": ["blade_straight", "blade_leaf", "blade_curved", "blade_wavy", "blade_saw"], "long_from": 0.72, "long_to": 0.95, "wide_from": 0.85, "wide_to": 1.15,
			"strikes": 3, "feel": 0.0, "reach": 1.0, "hold": "Spin", "nouns": ["Sword", "Blade", "Edge"], "moves": [
			{"name": "Slash"}, {"name": "Back slash", "back": true}],
			"last": {"name": "Thrust", "kind": STAB, "damage": 1.5, "reach": 1.3, "wide": 22.0, "lunge": 26.0, "rest": 1.6}},
		"Greatsword": {"name": "Greatsword", "about": "Wide, slow swings that push everybody away.", "family": "Blade", "magic": false, "heads": ["blade_straight", "blade_broad", "blade_saw", "blade_wavy"], "long_from": 1.0, "long_to": 1.0, "wide_from": 1.3, "wide_to": 1.6,
			"strikes": 2, "feel": 0.6, "reach": 1.3, "hold": "Heavy blow", "nouns": ["Greatsword", "Claymore", "Cleaver"], "moves": [
			{"name": "Wide swing", "damage": 1.4, "push": 1.6, "angle": 1.3, "time": 1.3, "rest": 1.4}, {"name": "Wide back swing", "damage": 1.4, "push": 1.6, "angle": 1.3, "time": 1.3, "rest": 1.4, "back": true}],
			"last": {"name": "Overhead", "damage": 2.2, "push": 2.4, "angle": 0.6, "reach": 1.1, "ready": 0.15, "time": 1.2, "rest": 2.0, "lunge": 16.0}},
		"Dagger": {"name": "Dagger", "about": "Very quick, but the player has to come close.", "family": "Blade", "magic": false, "heads": ["blade_leaf", "blade_curved", "blade_straight", "blade_wavy"], "long_from": 0.3, "long_to": 0.45, "wide_from": 0.75, "wide_to": 0.95,
			"strikes": 3, "feel": -0.6, "reach": 0.8, "hold": "Leap forward", "nouns": ["Dagger", "Knife", "Fang"], "moves": [
			{"name": "Stab", "kind": STAB, "time": 0.9, "rest": 0.6, "damage": 0.7, "wide": 24.0, "lunge": 10.0}, {"name": "Slit", "damage": 0.75, "angle": 0.85, "time": 0.9, "rest": 0.6, "back": true}],
			"last": {"name": "Deep stab", "kind": STAB, "damage": 1.3, "reach": 1.1, "wide": 24.0, "lunge": 22.0, "rest": 1.5}},
		"Rapier": {"name": "Rapier", "about": "Long, narrow thrusts, one after the other.", "family": "Blade", "magic": false, "heads": ["blade_thin"], "long_from": 0.95, "long_to": 1.0, "wide_from": 0.8, "wide_to": 1.1,
			"strikes": 4, "feel": -0.4, "reach": 1.2, "hold": "Leap forward", "nouns": ["Rapier", "Needle", "Foil"], "moves": [
			{"name": "Thrust", "kind": STAB, "damage": 0.8, "reach": 1.1, "wide": 14.0, "rest": 0.7, "lunge": 6.0}, {"name": "Thrust again", "kind": STAB, "damage": 0.8, "reach": 1.15, "wide": 14.0, "rest": 0.7, "lunge": 8.0}],
			"last": {"name": "Lunge", "kind": STAB, "damage": 1.7, "reach": 1.3, "wide": 18.0, "lunge": 48.0, "rest": 1.8}},
		"Spear": {"name": "Spear", "about": "Hits from far away, but only straight ahead.", "family": "Spear", "heads": ["spear_leaf", "spear_trident", "spear_halberd"], "long_from": 0.95, "long_to": 1.0, "wide_from": 0.8, "wide_to": 1.15,
			"strikes": 3, "feel": 0.1, "reach": 1.5, "hold": "Leap forward", "nouns": ["Spear", "Pike", "Lance"], "moves": [
			{"name": "Thrust", "kind": STAB, "reach": 1.05, "wide": 16.0}, {"name": "Thrust again", "kind": STAB, "reach": 1.05, "wide": 16.0}],
			"last": {"name": "Sweep", "angle": 2.0, "reach": 0.85, "damage": 0.8, "push": 1.8, "rest": 1.5}},
		"Axe": {"name": "Axe", "about": "Strong swings, a little slower than a sword.", "family": "Axe", "heads": ["axe_one_side", "axe_two_sides", "axe_bearded"], "long_from": 0.8, "long_to": 0.95, "wide_from": 0.9, "wide_to": 1.25,
			"strikes": 2, "feel": 0.35, "reach": 1.0, "hold": "Spin", "nouns": ["Axe", "Hatchet", "Splitter"], "moves": [
			{"name": "Chop", "damage": 1.3, "push": 1.3, "angle": 0.9, "rest": 1.2}, {"name": "Back chop", "damage": 1.3, "push": 1.3, "angle": 0.9, "rest": 1.2, "back": true}],
			"last": {"name": "Whirl", "kind": SPIN, "damage": 1.4, "push": 1.5, "time": 1.4, "rest": 1.7}},
		"Hammer": {"name": "Hammer", "about": "Slow, very strong, throws enemies back.", "family": "Hammer", "heads": ["hammer_block", "hammer_spiked_ball", "hammer_round"], "long_from": 0.75, "long_to": 0.95, "wide_from": 0.85, "wide_to": 1.1,
			"strikes": 2, "feel": 0.8, "reach": 1.0, "hold": "Heavy blow", "nouns": ["Hammer", "Mace", "Maul"], "moves": [
			{"name": "Heavy swing", "ready": 0.12, "damage": 1.8, "push": 2.0, "time": 1.3, "rest": 1.6}, {"name": "Heavy back swing", "ready": 0.12, "damage": 1.8, "push": 2.0, "time": 1.3, "rest": 1.6, "back": true}],
			"last": {"name": "Slam", "kind": SPIN, "ready": 0.25, "damage": 2.4, "push": 2.5, "time": 1.4, "rest": 2.0}},
		"Scythe": {"name": "Scythe", "about": "Swings around most of the player; made for many enemies.", "family": "Scythe", "heads": ["scythe_long", "scythe_short"], "long_from": 0.9, "long_to": 1.0, "wide_from": 0.85, "wide_to": 1.2,
			"strikes": 3, "feel": 0.4, "reach": 1.25, "hold": "Spin", "nouns": ["Scythe", "Reaper", "Sickle"], "moves": [
			{"name": "Reap", "angle": 1.7, "damage": 1.1, "time": 1.3, "rest": 1.2}, {"name": "Reap back", "angle": 1.7, "damage": 1.1, "time": 1.3, "rest": 1.2, "back": true}],
			"last": {"name": "Harvest", "kind": SPIN, "damage": 1.6, "reach": 1.1, "time": 1.6, "rest": 1.8}},
		"Bow": {"name": "Bow", "about": "Arrows from far away.", "family": "Bow", "heads": ["bow_simple", "bow_recurve"], "long_from": 1.0, "long_to": 1.0, "wide_from": 0.9, "wide_to": 1.2,
			"strikes": 1, "feel": 0.1, "reach": 1.0, "hold": "Piercing shot", "nouns": ["Bow", "Longbow", "Stringer"], "shot": "res://art/arrow.svg", "magic": false, "moves": [
			{"name": "Arrow", "kind": SHOT, "ready": 0.12, "shot_speed": 560.0, "shot_reach": 420.0, "rest": 1.8}],
			"last": {"name": "Two arrows", "kind": SHOT, "ready": 0.14, "shots": 2, "spread": 8.0, "damage": 0.8, "shot_speed": 560.0, "shot_reach": 420.0, "rest": 2.2}},
		"Crossbow": {"name": "Crossbow", "about": "One strong bolt, then a long wait.", "family": "Bow", "heads": ["bow_crossbow"], "long_from": 1.0, "long_to": 1.0, "wide_from": 0.9, "wide_to": 1.3,
			"strikes": 1, "feel": 0.8, "reach": 1.15, "hold": "Exploding shot", "nouns": ["Crossbow", "Arbalest", "Bolt Thrower"], "shot": "res://art/arrow.svg", "magic": false, "moves": [
			{"name": "Bolt", "kind": SHOT, "ready": 0.05, "damage": 2.4, "push": 2.0, "shot_speed": 760.0, "shot_reach": 440.0, "shot_size": 7.0, "pierces": 1, "rest": 3.2}],
			"last": {"name": "Heavy bolt", "kind": SHOT, "ready": 0.1, "damage": 3.0, "push": 2.6, "shot_speed": 760.0, "shot_reach": 440.0, "shot_size": 8.0, "pierces": 3, "rest": 3.6}},
		"Staff": {"name": "Staff", "about": "Shots that find their way to the enemy.", "family": "Staff", "heads": ["staff_crystal", "staff_orb", "staff_ring", "staff_star", "staff_moon"], "long_from": 0.95, "long_to": 1.0, "wide_from": 0.9, "wide_to": 1.25,
			"strikes": 2, "feel": 0.2, "reach": 1.0, "hold": "Ring of shots", "nouns": ["Staff", "Rod", "Scepter"], "moves": [
			{"name": "Bolt", "kind": SHOT, "shot_speed": 330.0, "shot_reach": 360.0, "shot_size": 9.0, "turns": 110.0, "rest": 1.8}],
			"last": {"name": "Big bolt", "kind": SHOT, "ready": 0.1, "damage": 1.8, "shot_speed": 280.0, "shot_reach": 360.0, "shot_size": 13.0, "turns": 110.0, "blast": 45.0, "rest": 2.4}},
		"Wand": {"name": "Wand", "about": "Many small, quick shots.", "family": "Staff", "heads": ["staff_star", "staff_orb", "staff_crystal", "staff_moon"], "long_from": 0.45, "long_to": 0.6, "wide_from": 0.75, "wide_to": 0.95,
			"strikes": 3, "feel": -0.6, "reach": 0.75, "hold": "Fan", "nouns": ["Wand", "Twig", "Baton"], "moves": [
			{"name": "Spark", "kind": SHOT, "damage": 0.6, "shot_speed": 420.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 0.8}],
			"last": {"name": "Three sparks", "kind": SHOT, "damage": 0.5, "shots": 3, "spread": 28.0, "shot_speed": 420.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 1.5}},
		"Throwing knives": {"name": "Throwing knives", "about": "Several knives at once; best from nearby.", "family": "Blade", "magic": false, "heads": ["blade_leaf", "blade_straight", "blade_thin"], "long_from": 0.28, "long_to": 0.4, "wide_from": 0.6, "wide_to": 0.8,
			"strikes": 1, "feel": -0.2, "reach": 0.7, "hold": "Ring of shots", "nouns": ["Knives", "Throwing Knives", "Darts"], "moves": [
			{"name": "Knives", "kind": SHOT, "shots": 3, "spread": 28.0, "damage": 0.55, "shot_speed": 520.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 1.5}],
			"last": {"name": "Five knives", "kind": SHOT, "shots": 5, "spread": 50.0, "damage": 0.5, "shot_speed": 520.0, "shot_reach": 340.0, "shot_size": 6.0, "rest": 2.0}},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": "", "tip": "Also the first sentence the player reads"},
		{"key": "family", "title": "Is held like", "type": "one", "records": "weapon_families", "start": "Blade", "again": true},
		{"key": "heads", "title": "Heads", "type": "several", "records": "weapon_parts", "part": "head", "start": [], "tip": "None ticked: all of its family"},
		{"key": "long_from", "title": "Length: from", "type": "number", "start": 0.8, "low": 0.2, "high": 1, "step": 0.01},
		{"key": "long_to", "title": "Length: to", "type": "number", "start": 1.0, "low": 0.2, "high": 1, "step": 0.01},
		{"key": "wide_from", "title": "Width: from", "type": "number", "start": 0.9, "low": 0.4, "high": 1.7, "step": 0.01},
		{"key": "wide_to", "title": "Width: to", "type": "number", "start": 1.1, "low": 0.4, "high": 1.7, "step": 0.01},
		{"key": "moves", "title": "Moves", "type": "moves", "start": [], "tip": "One after the other, again from the first one if there are more strikes than moves"},
		{"key": "last", "title": "The last strike", "type": "move", "start": {}, "none": "Like the others", "tip": "Ends every round"},
		{"key": "strikes", "title": "Strikes in a row", "type": "number", "start": 3, "low": 1, "high": 20, "step": 1},
		{"key": "hold", "title": "Holding the button", "type": "one", "records": "weapon_holds", "none": "Nothing", "start": ""},
		{"key": "feel", "title": "Quick (-1) or heavy (1)", "type": "number", "start": 0.0, "low": -1, "high": 1, "step": 0.05, "tip": "How its moves already feel"},
		{"key": "reach", "title": "Reach", "type": "number", "start": 1.0, "low": 0.1, "high": 10, "step": 0.05, "unit": "×"},
		{"key": "shot", "title": "Picture of its shots", "type": "icon", "start": ""},
		{"key": "magic", "title": "Fire, ice... change that picture", "type": "flag", "start": true},
		{"key": "nouns", "title": "Its names", "type": "words", "start": [], "tip": "With commas in between"},
	],
}

const HOLDS := {
	"file": "weapon_holds", "title": "Charged moves",
	"about": "What holding the button can do. \"Keep\" at a charged move on the page Moves adds one.",
	"first": {
		"Spin": {"name": "Spin", "move": {"name": "Spin", "kind": SPIN, "damage": 2.2, "push": 1.6, "reach": 1.1, "time": 1.6, "rest": 1.6}},
		"Heavy blow": {"name": "Heavy blow", "move": {"name": "Heavy blow", "damage": 3.2, "push": 3.0, "angle": 0.8, "reach": 1.15, "time": 1.3, "rest": 2.2, "lunge": 20.0}},
		"Leap forward": {"name": "Leap forward", "move": {"name": "Leap", "kind": STAB, "damage": 2.6, "reach": 1.2, "wide": 26.0, "lunge": 110.0, "safe": true, "time": 1.4, "rest": 1.8}},
		"Fan": {"name": "Fan", "move": {"name": "Fan", "kind": SHOT, "shots": 5, "spread": 60.0, "damage": 0.8, "shot_reach": 260.0, "shot_size": 8.0, "rest": 1.8}},
		"Ring of shots": {"name": "Ring of shots", "move": {"name": "Ring of shots", "kind": SHOT, "shots": 12, "spread": 360.0, "damage": 0.7, "shot_reach": 220.0, "shot_size": 8.0, "rest": 2.0}},
		"Exploding shot": {"name": "Exploding shot", "move": {"name": "Exploding shot", "kind": SHOT, "damage": 2.4, "blast": 70.0, "shot_speed": 320.0, "shot_size": 11.0, "rest": 2.2}},
		"Piercing shot": {"name": "Piercing shot", "move": {"name": "Piercing shot", "kind": SHOT, "damage": 2.6, "pierces": 10, "shot_speed": 760.0, "shot_reach": 520.0, "shot_size": 9.0, "rest": 2.2}},
	},
	"columns": [
		{"key": "move", "title": "The move", "type": "move", "start": {}},
	],
}

const EXTRAS := {
	"file": "weapon_extras", "title": "Extras",
	"about": "\"What else it does\" on the New weapon page: a power, or a value that changes while it is worn.",
	"first": {
		"Steals life": {"name": "Steals life", "tip": "15% of the hits give 1 health back", "power": {"when": "hits", "chance": 0.15, "does": "heal", "amount": 1}},
		"Blast on a kill": {"name": "Blast on a kill", "tip": "Whoever dies explodes and hurts the others", "share": 0.8, "power": {"when": "kills", "does": "blast", "radius": 90.0}},
		"Chain lightning": {"name": "Chain lightning", "tip": "25% of the hits jump to three more enemies", "share": 0.5, "power": {"when": "hits", "chance": 0.25, "does": "chain", "count": 3, "radius": 130.0}},
		"Shots all around": {"name": "Shots all around", "tip": "Eight shots every 5 seconds", "share": 0.5, "power": {"when": "every", "seconds": 5.0, "does": "shots", "count": 8, "angle": 360.0, "reach": 220.0}},
		"Strikes back": {"name": "Strikes back", "tip": "Whoever hurts the player gets a blast", "share": 0.8, "power": {"when": "hurt", "does": "blast", "radius": 95.0, "push": 90.0}},
		"Rush after a kill": {"name": "Rush after a kill", "tip": "The player is faster for a while", "power": {"when": "kills", "does": "effect", "to": "self", "effect": "haste"}},
		"Critical hits": {"name": "Critical hits", "tip": "15% of the hits are critical", "does": "value", "value": "critical_chance", "amount": 0.15},
		"Light step": {"name": "Light step", "tip": "The player walks 10% faster", "does": "value", "value": "walk_speed", "amount": 1.1, "action": "multiply"},
	},
	"columns": [
		{"key": "tip", "title": "Explanation", "type": "text", "start": ""},
		{"key": "does", "title": "It is", "type": "choice", "start": "power", "again": true, "options": {"power": "a power", "value": "a value that changes"}},
		{"key": "power", "title": "The power", "type": "power", "start": {}, "only": ["does", ["power"]]},
		{"key": "share", "title": "Does", "type": "number", "start": 0.0, "low": 0, "high": 20, "step": 0.05, "unit": "× a hit", "only": ["does", ["power"]], "tip": "Damage compared with one hit of the weapon, and of its kind. 0: as written in the power"},
		{"key": "value", "title": "Changes", "type": "one", "values": true, "start": "sword_damage", "only": ["does", ["value"]]},
		{"key": "action", "title": "How", "type": "one", "start": "add", "records": "value_actions", "only": ["does", ["value"]]},
		{"key": "amount", "title": "Amount", "type": "number", "start": 1.0, "low": -1000, "high": 1000, "step": 0.01, "only": ["does", ["value"]]},
	],
}

const FAMILIES := {
	"file": "weapon_families", "title": "How weapons are held", "least": 1,
	"about": "What is drawn below the head of a weapon.",
	"first": {
		"Blade": {"name": "Blade", "built": "grip", "guard": true},
		"Axe": {"name": "Axe", "built": "stick"},
		"Hammer": {"name": "Hammer", "built": "stick"},
		"Spear": {"name": "Spear", "built": "stick", "pommel": false, "mark": false},
		"Scythe": {"name": "Scythe", "built": "stick", "mark": false},
		"Bow": {"name": "Bow", "built": "none", "pommel": false, "mark": false},
		"Staff": {"name": "Staff", "built": "stick", "pommel": false, "mark": false},
		"Bare": {"name": "Only the head", "built": "none", "pommel": false, "mark": false},
	},
	"columns": [
		{"key": "built", "title": "Below the head", "type": "choice", "start": "grip", "options": {"grip": "a short grip", "stick": "a long stick", "none": "nothing"}, "tip": "For heads that were drawn on the page Weapon Shapes. Those that came with the editor bring their own."},
		{"key": "guard", "title": "Has a guard", "type": "flag", "start": false},
		{"key": "pommel", "title": "Has an end", "type": "flag", "start": true},
		{"key": "mark", "title": "Something on the head", "type": "flag", "start": true},
	],
}

const PARTS := {
	"file": "weapon_parts", "title": "Weapon shapes",
	"used_in": [], "about": "Heads, guards, lights... The page Weapon Shapes draws new ones and changes these.",
	"first": {
		"blade_straight": {"name": "Straight", "layer": "head", "family": "Blade", "draws": "Blade/Straight"},
		"blade_leaf": {"name": "Leaf", "layer": "head", "family": "Blade", "draws": "Blade/Leaf"},
		"blade_curved": {"name": "Curved", "layer": "head", "family": "Blade", "draws": "Blade/Curved"},
		"blade_wavy": {"name": "Wavy", "layer": "head", "family": "Blade", "draws": "Blade/Wavy"},
		"blade_thin": {"name": "Thin", "layer": "head", "family": "Blade", "draws": "Blade/Thin"},
		"blade_broad": {"name": "Broad", "layer": "head", "family": "Blade", "draws": "Blade/Broad"},
		"blade_saw": {"name": "Saw", "layer": "head", "family": "Blade", "draws": "Blade/Saw"},
		"blade_broken": {"name": "Broken", "layer": "head", "family": "Blade", "draws": "Blade/Broken"},
		"axe_one_side": {"name": "One side", "layer": "head", "family": "Axe", "draws": "Axe/One side"},
		"axe_two_sides": {"name": "Two sides", "layer": "head", "family": "Axe", "draws": "Axe/Two sides"},
		"axe_bearded": {"name": "Bearded", "layer": "head", "family": "Axe", "draws": "Axe/Bearded"},
		"hammer_block": {"name": "Block", "layer": "head", "family": "Hammer", "draws": "Hammer/Block"},
		"hammer_spiked_ball": {"name": "Spiked ball", "layer": "head", "family": "Hammer", "draws": "Hammer/Spiked ball"},
		"hammer_round": {"name": "Round", "layer": "head", "family": "Hammer", "draws": "Hammer/Round"},
		"spear_leaf": {"name": "Leaf", "layer": "head", "family": "Spear", "draws": "Spear/Leaf"},
		"spear_trident": {"name": "Trident", "layer": "head", "family": "Spear", "draws": "Spear/Trident"},
		"spear_halberd": {"name": "Halberd", "layer": "head", "family": "Spear", "draws": "Spear/Halberd"},
		"scythe_long": {"name": "Long", "layer": "head", "family": "Scythe", "draws": "Scythe/Long"},
		"scythe_short": {"name": "Short", "layer": "head", "family": "Scythe", "draws": "Scythe/Short"},
		"bow_simple": {"name": "Simple", "layer": "head", "family": "Bow", "draws": "Bow/Simple"},
		"bow_recurve": {"name": "Recurve", "layer": "head", "family": "Bow", "draws": "Bow/Recurve"},
		"bow_crossbow": {"name": "Crossbow", "layer": "head", "family": "Bow", "draws": "Bow/Crossbow"},
		"staff_crystal": {"name": "Crystal", "layer": "head", "family": "Staff", "draws": "Staff/Crystal"},
		"staff_orb": {"name": "Orb", "layer": "head", "family": "Staff", "draws": "Staff/Orb"},
		"staff_ring": {"name": "Ring", "layer": "head", "family": "Staff", "draws": "Staff/Ring"},
		"staff_star": {"name": "Star", "layer": "head", "family": "Staff", "draws": "Staff/Star"},
		"staff_moon": {"name": "Moon", "layer": "head", "family": "Staff", "draws": "Staff/Moon"},
		"guard_none": {"name": "Small", "layer": "guard", "draws": "None"},
		"guard_bar": {"name": "Bar", "layer": "guard", "draws": "Bar"},
		"guard_curved": {"name": "Curved", "layer": "guard", "draws": "Curved"},
		"guard_wings": {"name": "Wings", "layer": "guard", "draws": "Wings"},
		"guard_disc": {"name": "Disc", "layer": "guard", "draws": "Disc"},
		"pommel_none": {"name": "None", "layer": "pommel", "draws": "None"},
		"pommel_ball": {"name": "Ball", "layer": "pommel", "draws": "Ball"},
		"pommel_gem": {"name": "Gem", "layer": "pommel", "draws": "Gem"},
		"pommel_ring": {"name": "Ring", "layer": "pommel", "draws": "Ring"},
		"mark_none": {"name": "None", "layer": "mark", "draws": "None"},
		"mark_groove": {"name": "Groove", "layer": "mark", "draws": "Groove"},
		"mark_edge": {"name": "Edge", "layer": "mark", "draws": "Edge"},
		"mark_runes": {"name": "Runes", "layer": "mark", "draws": "Runes"},
		"mark_cracks": {"name": "Cracks", "layer": "mark", "draws": "Cracks"},
		"light_none": {"name": "None", "layer": "light", "draws": "None"},
		"light_glow": {"name": "Glow", "layer": "light", "draws": "Glow"},
		"light_flames": {"name": "Flames", "layer": "light", "draws": "Flames"},
		"light_frost": {"name": "Frost", "layer": "light", "draws": "Frost"},
		"light_sparks": {"name": "Sparks", "layer": "light", "draws": "Sparks"},
		"light_drops": {"name": "Drops", "layer": "light", "draws": "Drops"},
	},
	"columns": [
		{"key": "layer", "title": "Belongs to", "type": "choice", "start": "head", "again": true, "options": LAYERS},
		{"key": "family", "title": "Held like", "type": "one", "records": "weapon_families", "start": "Blade", "only": ["layer", ["head"]]},
		{"key": "pieces", "title": "Its shape", "type": "shape", "start": [], "tip": "Drawn on the page Weapon Shapes"},
		{"key": "grows", "title": "Longer weapon: longer shape", "type": "flag", "start": true, "only": ["layer", ["head"]], "tip": "On for blades. Off: it keeps its size and only sits higher"},
		{"key": "every", "title": "Again every", "type": "number", "start": 0.0, "low": 0, "high": 60, "step": 0.5, "unit": "px", "only": ["layer", ["mark"]], "tip": "Repeated down the head. 0: only once"},
		{"key": "halo", "title": "A soft light behind the head", "type": "flag", "start": true, "only": ["layer", ["light"]]},
	],
}

const MATERIALS := {
	"file": "weapon_materials", "title": "Materials", "least": 1,
	"about": "From the poorest to the finest: \"Make a series...\" goes along this list. What each rarity is made of is in \"How rare items are\".",
	"first": {
		"Rust": {"name": "Rust", "color": Color("#b57d57"), "trim": Color("#7d5a48"), "called": ["Rusty"]},
		"Wood": {"name": "Wood", "color": Color("#c08e5c"), "trim": Color("#8a5a33"), "called": ["Wooden"]},
		"Bone": {"name": "Bone", "color": Color("#ece2c8"), "trim": Color("#b8a883")},
		"Bronze": {"name": "Bronze", "color": Color("#d69a55"), "trim": Color("#96623a")},
		"Iron": {"name": "Iron", "color": Color("#b9c0cc"), "trim": Color("#7f8798")},
		"Steel": {"name": "Steel", "color": Color("#dde3ee"), "trim": Color("#8b93a6")},
		"Silver": {"name": "Silver", "color": Color("#f1f5fb"), "trim": Color("#a9b4c8")},
		"Gold": {"name": "Gold", "color": Color("#f5d566"), "trim": Color("#b98a2c"), "called": ["Golden"]},
		"Crystal": {"name": "Crystal", "color": Color("#a8ebf7"), "trim": Color("#5fa8d0")},
		"Obsidian": {"name": "Obsidian", "color": Color("#5b5476"), "trim": Color("#393250")},
		"Blood": {"name": "Blood", "color": Color("#d65358"), "trim": Color("#7a2b38"), "ladder": false},
	},
	"columns": [
		{"key": "color", "title": "Color of the head", "type": "color", "start": Color("#b9c0cc")},
		{"key": "trim", "title": "Color of the fittings", "type": "color", "start": Color("#7f8798")},
		{"key": "called", "title": "Other words for it", "type": "words", "start": [], "tip": "\"Rusty\" for rust: a series from a Rusty Sword knows what it is made of"},
		{"key": "ladder", "title": "A step in a series", "type": "flag", "start": true},
	],
}

const COLORS := {
	"file": "weapon_colors", "title": "Weapon colors", "fixed": true,
	"about": "Colors that are picked by chance.",
	"first": {
		"grips": {"name": "Grips", "colors": [Color("#6b4226"), Color("#7d5232"), Color("#4a3b5c"), Color("#3d4a5c"), Color("#5c3540"), Color("#a56d3e"), Color("#40543f")]},
		"gems": {"name": "Gems and light, without a kind of damage", "colors": [Color("#e0564b"), Color("#5cb8e8"), Color("#8fd07a"), Color("#b98af0"), Color("#f2cf5b"), Color("#f08ac0")]},
	},
	"columns": [
		{"key": "colors", "title": "Colors", "type": "colors", "start": []},
	],
}

const WORDS := {
	"file": "weapon_words", "title": "Words for names", "fixed": true,
	"about": "What names of weapons are put together from, besides the material, the kind and the words of the damage. With commas in between.",
	"first": {
		"quick": {"name": "Quicker than usual", "words": ["Swift", "Light", "Nimble", "Quick"]},
		"heavy": {"name": "Heavier than usual", "words": ["Heavy", "Mighty", "Crushing", "Giant's"]},
		"first": {"name": "One word: how it begins", "words": ["Dawn", "Night", "Storm", "Blood", "Star", "Grave", "Soul", "Raven", "Oath", "Moon"]},
		"second": {"name": "One word: how it ends", "words": ["breaker", "fang", "song", "bringer", "reaver", "whisper", "bane", "thorn", "render"]},
		"title": {"name": "Of the...", "words": ["King", "Wolf", "Old Guard", "Deep", "Forgotten"]},
	},
	"columns": [
		{"key": "words", "title": "Words", "type": "words", "start": []},
	],
}

const RULES := {
	"file": "weapon_rules", "title": "How weapons are made", "fixed": true,
	"about": "The numbers the New weapon page works with.",
	"first": {
		"far": {"name": "Damage of weapons that shoot", "amount": 0.5, "tip": "Compared with others: whoever stands far away is safer"},
		"first_strength": {"name": "The weakest weapon", "amount": 1.2, "tip": "Compared with the bare hand of the player, as long as there are no weapons"},
		"heavier": {"name": "Heavy: slower and stronger by", "amount": 1.7},
		"hold_time": {"name": "Seconds to hold for the charged move", "amount": 0.8},
		"hold_heavier": {"name": "Heavy: hold longer by", "amount": 1.4},
		"price_power": {"name": "Price: twice as strong costs 2 to the power of", "amount": 1.5},
		"first_price": {"name": "Price of the cheapest", "amount": 25.0, "tip": "As long as there are no weapons"},
		"most_strikes": {"name": "Most strikes in a row", "amount": 5.0},
		"spread_low": {"name": "By chance: weakest", "amount": 0.88, "tip": "Compared with what is usual for the rarity"},
		"spread_high": {"name": "By chance: strongest", "amount": 1.15},
		"feel_spread": {"name": "By chance: quicker or heavier by up to", "amount": 0.4},
		"reach_low": {"name": "By chance: shortest reach", "amount": 0.85},
		"reach_high": {"name": "By chance: longest reach", "amount": 1.2},
		"charged": {"name": "Charged moves: stronger than others by", "amount": 2.0, "tip": "\"+ Charged\" on the page Moves"},
		"series_count": {"name": "A series: how many", "amount": 4.0},
		"series_times": {"name": "A series: each stronger by", "amount": 1.25},
		"others_price": {"name": "Other items: twice as strong costs 2 to the power of", "amount": 2.0},
		"examples": {"name": "Properties by chance: examples shown", "amount": 10.0},
		"ideas": {"name": "Ideas shown by the makers", "amount": 8.0},
		"word_from": {"name": "Named \"Swift\" or \"Heavy\" from", "amount": 0.35, "tip": "How far it feels from its kind"},
	},
	"columns": [
		{"key": "amount", "title": "Number", "type": "number", "start": 1.0, "low": 0, "high": 1000, "step": 0.01},
		{"key": "tip", "title": "Explanation", "type": "text", "start": ""},
	],
}

const PRICE_STEPS := {
	"file": "price_steps", "title": "Rounding of prices", "least": 1,
	"about": "Nobody wants to read 1187. The makers of the Items screen round prices like this.",
	"first": {
		"small": {"name": "Small", "from": 0, "step": 1}, "middle": {"name": "Middle", "from": 20, "step": 5},
		"large": {"name": "Large", "from": 200, "step": 10}, "huge": {"name": "Huge", "from": 1000, "step": 50},
	},
	"columns": [
		{"key": "from", "title": "Prices from", "type": "number", "start": 0, "low": 0, "high": 10000000, "step": 1},
		{"key": "step", "title": "Rounded to", "type": "number", "start": 1, "low": 1, "high": 1000000, "step": 1, "tip": "5: 25, 30, 35..."},
	],
}

const COMBO_STARTS := {
	"file": "combo_starts", "title": "Ready rounds",
	"about": "\"Start from...\" on the page Moves. \"Keep the round...\" there adds one.",
	"first": {
		"sword": {"name": "Sword: two slashes, one thrust", "moves": [
			{"name": "Slash"},
			{"name": "Back slash", "back": true},
			{"name": "Thrust", "kind": STAB, "damage": 1.5, "reach": 1.3, "wide": 22.0, "lunge": 26.0, "rest": 1.6}]},
		"dagger": {"name": "Dagger: quick stabs", "moves": [
			{"name": "Stab", "kind": STAB, "time": 0.8, "rest": 0.5, "damage": 0.7, "reach": 0.8, "wide": 24.0, "lunge": 10.0},
			{"name": "Stab again", "kind": STAB, "time": 0.8, "rest": 0.5, "damage": 0.7, "reach": 0.8, "wide": 24.0, "lunge": 10.0},
			{"name": "Slit", "damage": 1.2, "angle": 0.9, "reach": 0.85, "lunge": 18.0, "rest": 1.6, "back": true}]},
		"spear": {"name": "Spear: far and narrow", "moves": [
			{"name": "Thrust", "kind": STAB, "reach": 1.6, "wide": 16.0},
			{"name": "Thrust again", "kind": STAB, "reach": 1.6, "wide": 16.0},
			{"name": "Sweep", "angle": 2.2, "reach": 1.3, "damage": 0.75, "push": 1.8, "rest": 1.5}]},
		"hammer": {"name": "Hammer: slow and heavy", "moves": [
			{"name": "Heavy swing", "ready": 0.25, "damage": 1.8, "push": 2.0, "time": 1.4, "rest": 1.8},
			{"name": "Slam", "kind": SPIN, "ready": 0.4, "damage": 2.4, "push": 2.5, "time": 1.4, "rest": 2.2}]},
		"bow": {"name": "Bow: one arrow", "moves": [
			{"name": "Arrow", "kind": SHOT, "ready": 0.12, "shot_speed": 560.0, "shot_reach": 420.0, "rest": 1.8}]},
		"staff": {"name": "Staff: shots that find their way", "moves": [
			{"name": "Bolt", "kind": SHOT, "shot_speed": 330.0, "shot_reach": 360.0, "shot_size": 9.0, "turns": 110.0, "rest": 2.0}]},
		"fan": {"name": "Fan: three knives", "moves": [
			{"name": "Knives", "kind": SHOT, "shots": 3, "spread": 30.0, "damage": 0.6, "shot_reach": 240.0, "rest": 1.6}]},
	},
	"columns": [
		{"key": "moves", "title": "Moves", "type": "moves", "start": []},
		{"key": "charged", "title": "Holding the button", "type": "move", "start": {}, "none": "Nothing"},
	],
}

const MOVE_STARTS := {
	"file": "move_starts", "title": "Ready moves",
	"about": "\"+ Move\" and \"+ Charged\" on the page Moves.",
	"first": {
		"swing": {"name": "Swing", "move": {"name": "Swing"}},
		"back_swing": {"name": "Back swing", "move": {"name": "Back swing", "back": true}},
		"stab": {"name": "Stab", "move": {"name": "Stab", "kind": STAB, "reach": 1.3, "wide": 20.0}},
		"lunge": {"name": "Lunge", "move": {"name": "Lunge", "kind": STAB, "reach": 1.2, "lunge": 60.0, "damage": 1.4, "ready": 0.08, "rest": 1.5}},
		"spin": {"name": "Spin", "move": {"name": "Spin", "kind": SPIN, "rest": 1.4}},
		"heavy_swing": {"name": "Heavy swing", "move": {"name": "Heavy swing", "ready": 0.3, "damage": 2.0, "push": 2.0, "rest": 1.8}},
		"shot": {"name": "Shot", "move": {"name": "Shot", "kind": SHOT}},
		"ring_of_shots": {"name": "Ring of shots", "move": {"name": "Ring of shots", "kind": SHOT, "shots": 10, "spread": 360.0, "damage": 0.7, "shot_reach": 200.0}},
		"exploding_shot": {"name": "Exploding shot", "move": {"name": "Exploding shot", "kind": SHOT, "blast": 60.0, "shot_speed": 300.0, "shot_size": 9.0, "rest": 2.0}},
	},
	"columns": [
		{"key": "move", "title": "The move", "type": "move", "start": {}},
	],
}

const EFFECT_STARTS := {
	"file": "effect_starts", "title": "Effects to begin with", "least": 1,
	"about": "What a new effect can begin as. To change one: make an effect like it, change it there, and keep it under the same name.",
	"first": {
		"damage_again_and_again": {"name": "Damage again and again", "values": {"damage": 1, "every": 1.0, "seconds": 4.0, "color": Color("#ff8a3c")}},
		"slower": {"name": "Slower", "values": {"walk": 0.6, "tempo": 0.8, "color": Color("#a9e4ff")}},
		"cannot_move": {"name": "Cannot move", "values": {"stops": true, "seconds": 1.2, "color": Color("#ffe45c")}},
		"takes_more_damage": {"name": "Takes more damage", "values": {"takes": 1.3, "color": Color("#c58af0")}},
		"does_less_damage": {"name": "Does less damage", "values": {"does": 0.7, "color": Color("#9aa3b8")}},
		"healing": {"name": "Healing", "values": {"damage": -1, "every": 1.0, "seconds": 4.0, "color": Color("#8fe07a")}},
		"faster": {"name": "Faster", "values": {"walk": 1.35, "color": Color("#8fe07a")}},
		"stronger": {"name": "Stronger", "values": {"does": 1.5, "color": Color("#ff8a80")}},
	},
	"columns": [
		{"key": "about", "title": "Explanation", "type": "text", "start": ""},
	],
}

const LEVEL_PLANS := {
	"file": "level_plans", "title": "Improvements", "least": 1,
	"about": "Ready ways to improve an item, for the page Levels. The New weapon page and the New item page use the ticked ones.",
	"first": {
		"three": {"name": "Three levels: + 1 Sword Damage", "count": 3, "value": "sword_damage", "action": "add", "amount": 1.0, "first": 0.6, "dearer": 1.63, "for": ["weapons"]},
		"armor": {"name": "Three levels: + 1 Armor", "count": 3, "value": "armor", "action": "add", "amount": 1.0, "first": 0.6, "dearer": 1.63, "for": ["others"]},
		"five": {"name": "Five levels: × 1.1 Sword Damage", "count": 5, "value": "sword_damage", "action": "multiply", "amount": 1.1, "first": 0.4, "dearer": 1.5},
	},
	"columns": [
		{"key": "count", "title": "Levels", "type": "number", "start": 3, "low": 1, "high": 50, "step": 1},
		{"key": "value", "title": "Each one changes", "type": "one", "values": true, "start": "sword_damage"},
		{"key": "action", "title": "How", "type": "one", "start": "add", "records": "value_actions"},
		{"key": "amount", "title": "Amount", "type": "number", "start": 1.0, "low": -1000, "high": 1000, "step": 0.01},
		{"key": "first", "title": "The first costs", "type": "number", "start": 0.6, "low": 0, "high": 100, "step": 0.05, "unit": "× the item"},
		{"key": "dearer", "title": "Each next one", "type": "number", "start": 1.6, "low": 0.1, "high": 100, "step": 0.05, "unit": "× the one before"},
		{"key": "for", "title": "Used for new", "type": "tags", "start": [], "options": {"weapons": "weapons", "others": "other things that are worn"}, "tip": "The first ticked one is taken"},
	],
}

const ROLL_STARTS := {
	"file": "roll_starts", "title": "Properties by chance",
	"about": "\"Iron Sword of the Hawk\": what an item that is found can have. The page Levels offers all of them, the makers use the ticked ones.",
	"first": {
		"power": {"name": "of Power", "value": "sword_damage", "action": "add", "from": 1.0, "to": 2.0, "for": ["weapons"]},
		"speed": {"name": "of Speed", "value": "sword_rest", "action": "multiply", "from": 0.8, "to": 0.95, "for": ["weapons"]},
		"hawk": {"name": "of the Hawk", "value": "critical_chance", "action": "add", "from": 0.05, "to": 0.15, "for": ["weapons"]},
		"reach": {"name": "of Reach", "value": "sword_reach", "action": "add", "from": 4.0, "to": 12.0, "for": ["weapons"]},
		"life": {"name": "of Life", "value": "max_health", "action": "add", "from": 1.0, "to": 2.0, "for": ["others"]},
		"stone": {"name": "of Stone", "value": "armor", "action": "add", "from": 1.0, "to": 1.0, "for": ["others"]},
		"wind": {"name": "of the Wind", "value": "walk_speed", "action": "multiply", "from": 1.03, "to": 1.1, "for": ["others"]},
	},
	"columns": [
		{"key": "value", "title": "Changes", "type": "one", "values": true, "start": "sword_damage"},
		{"key": "action", "title": "How", "type": "one", "start": "add", "records": "value_actions"},
		{"key": "from", "title": "From", "type": "number", "start": 1.0, "low": -1000, "high": 1000, "step": 0.01},
		{"key": "to", "title": "To", "type": "number", "start": 2.0, "low": -1000, "high": 1000, "step": 0.01},
		{"key": "weight", "title": "Comes", "type": "number", "start": 1.0, "low": 0, "high": 100, "step": 0.1, "unit": "×", "tip": "2 comes twice as often as 1"},
		{"key": "for", "title": "Used for new", "type": "tags", "start": [], "options": {"weapons": "weapons", "others": "other things that are worn"}},
	],
}


# --- Reading them -------------------------------------------------------------


static func rule(key: String) -> float:
	return MadeLists.value(RULES, key, "amount")


static func words(key: String) -> Array:
	return MadeLists.value(WORDS, key, "words")


static func colors(key: String) -> Array:
	return MadeLists.value(COLORS, key, "colors")


## Keys of the shapes of a layer; heads: only those of a family.
static func parts(layer: String, family := "") -> Array:
	return MadeLists.records(PARTS).keys().filter(func(key: String) -> bool:
		return MadeLists.value(PARTS, key, "layer") == layer and (family == "" or MadeLists.value(PARTS, key, "family") == family))


## The heads of a kind of weapon that are there; all of its family if none is ticked.
static func heads_of(kind: String) -> Array:
	var able := parts("head", MadeLists.value(KINDS, kind, "family"))
	var ticked: Array = MadeLists.value(KINDS, kind, "heads").filter(func(key: String) -> bool: return MadeLists.has(PARTS, key))
	return ticked if ticked else able


## Records of this list for new "weapons" or "others".
static func used_for(list: Dictionary, what: String) -> Array:
	return MadeLists.records(list).keys().filter(func(key: String) -> bool: return what in MadeLists.value(list, key, "for"))


static func change_of(value: String, action: String, amount: float) -> ValueChange:
	var made := ValueChange.new()
	made.value = value
	made.action = action
	made.amount = amount
	return made


static func roll_from(key: String) -> ItemRoll:
	var made := ItemRoll.new()
	made.name = MadeLists.title(ROLL_STARTS, key)
	made.value = MadeLists.value(ROLL_STARTS, key, "value")
	made.action = MadeLists.value(ROLL_STARTS, key, "action")
	made.from = MadeLists.value(ROLL_STARTS, key, "from")
	made.to = MadeLists.value(ROLL_STARTS, key, "to")
	made.weight = MadeLists.value(ROLL_STARTS, key, "weight")
	return made


## The improvements of a plan. price: of the item.
static func levels_from(plan: String, price: float) -> Array[ItemLevel]:
	var result: Array[ItemLevel] = []
	var now: float = price * MadeLists.value(LEVEL_PLANS, plan, "first")
	for i in int(MadeLists.value(LEVEL_PLANS, plan, "count")):
		var made := ItemLevel.new()
		made.price = round_price(now)
		made.changes.append(change_of(MadeLists.value(LEVEL_PLANS, plan, "value"), MadeLists.value(LEVEL_PLANS, plan, "action"), MadeLists.value(LEVEL_PLANS, plan, "amount")))
		result.append(made)
		now *= MadeLists.value(LEVEL_PLANS, plan, "dearer")
	return result


static func round_price(price: float) -> int:
	var step := 1.0
	var most := -1.0
	for key: String in MadeLists.records(PRICE_STEPS):
		var from: float = MadeLists.value(PRICE_STEPS, key, "from")
		if price >= from and from > most:
			most = from
			step = MadeLists.value(PRICE_STEPS, key, "step")
	return maxi(roundi(snappedf(price, step)), 1)


## A move from its settings, and its settings from a move.
static func move_from(settings: Dictionary) -> WeaponMove:
	var made := WeaponMove.new()
	for key: String in settings:
		made.set(key, settings[key])
	return made


static func settings_of(move: WeaponMove) -> Dictionary:
	return {"name": move.name}.merged(EnemyLists.values_of(move)) if move else {}


static func power_from(settings: Dictionary) -> FightPower:
	var made := FightPower.new()
	for key: String in settings:
		made.set(key, settings[key])
	return made
