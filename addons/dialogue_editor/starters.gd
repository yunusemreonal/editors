@tool
extends RefCounted
## Ready-made sets for Talks > Definitions > Templates.


static func all() -> Array[Dictionary]:
	return [
		{"title": "Persuade, threaten, lie", "note": "Kinds of answers for role-playing games, with a word before them, and answers that show what they need.", "lists": {
			"answer_tones": {"persuade": {"name": "Persuade", "color": Color("#8fc4e8"), "before": "[Persuade] "}, "threaten": {"name": "Threaten", "color": Color("#e0705a"), "before": "[Threaten] "},
				"lie": {"name": "Lie", "color": Color("#c48ad0"), "before": "[Lie] "}, "action": {"name": "Action", "color": Color("#e8c94a"), "before": "* "}},
			"answer_locks": {"needs": {"name": "shown with what it needs", "text": "({why})"}}}},
		{"title": "Letters, signs, thoughts", "note": "Looks of the window and kinds of boxes for words that nobody says aloud.", "lists": {
			"talk_looks": {"letter": {"name": "Letter", "place": "middle", "width": 520.0, "face": "none", "named": false, "speed": 0.0, "voice": false, "color": Color("#fff3d0")},
				"whisper": {"name": "Whisper", "speed": 60.0, "color": Color(1, 1, 1, 0.8)}, "title": {"name": "Title", "place": "top", "width": 700.0, "face": "none", "named": false, "speed": 40.0, "voice": false}},
			"talk_boxes": {"letter": {"name": "Letter", "does": "talk", "color": Color("#c9b27a"), "silent": true, "look": "letter", "about": "A letter or a sign to read"},
				"thought": {"name": "Thought", "does": "talk", "color": Color("#8a9ab0"), "silent": true, "look": "thought", "about": "What the player thinks"}}}},
		{"title": "More effects", "note": "Colors, sizes and pauses for the { } menu.", "lists": {
			"talk_effects": {"whispered": {"name": "Whispered", "before": "[font_size=16][i]", "after": "[/i][/font_size]"}, "gold": {"name": "Gold", "before": "[color=#b8860b]", "after": "[/color]"}, "blue": {"name": "Blue", "before": "[color=#2e6fb0]", "after": "[/color]"},
				"green": {"name": "Green", "before": "[color=#3a8a4a]", "after": "[/color]"}, "fast": {"name": "Fast", "before": "[speed=2.5]", "after": "[speed=1]"}, "long_pause": {"name": "Long pause", "before": "[pause=1.5]"}, "trembling": {"name": "Trembling", "before": "[shake rate=8 level=4]", "after": "[/shake]"},
				"crossed_out": {"name": "Crossed out", "before": "[s]", "after": "[/s]"}}}},
		{"title": "Quests", "note": "Kinds of conversations with their own mark over the character.", "lists": {
			"talk_kinds": {"quest_new": {"name": "New quest", "color": Color("#f2c94c"), "priority": 3, "mark": "!", "mark_color": Color("#f2c94c")}, "quest_done": {"name": "Quest is done", "color": Color("#8fd07a"), "priority": 4, "mark": "?", "mark_color": Color("#8fd07a")},
				"quest_waits": {"name": "Quest goes on", "color": Color("#9a9a9a"), "priority": 1, "mark": "?", "mark_color": Color("#9a9a9a")}, "secret": {"name": "Secret", "color": Color("#c48ad0"), "priority": 2, "mark": "…", "mark_color": Color("#c48ad0")}}}},
		{"title": "More ways to come back", "note": "How often a conversation comes.", "lists": {
			"talk_repeats": {"three_times": {"name": "Three times per game", "times": 3, "sign": "3×"}, "every_other_day": {"name": "Every other day", "days": 2, "sign": "1×/2"}, "monthly": {"name": "Once in 28 days", "days": 28, "sign": "1×/28"}}}},
	]
