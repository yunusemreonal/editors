@tool
extends RefCounted
## Ready-made sets for Characters > Definitions > Templates.


static func all() -> Array[Dictionary]:
	return [
		{"title": "Love and marriage", "note": "Besides friendship also love, with levels from a first look to marriage, and gifts that count for it. Count it for a character in its Friendship tab.", "lists": {
			"feelings": {"love": {"name": "Love", "icon": "res://addons/ui_kit/icons/heart.svg", "most": 100}},
			"friend_levels": {"curious": {"name": "Curious", "from": 0, "of": "love", "color": Color("#e8b0c0")}, "in_love": {"name": "In love", "from": 40, "of": "love", "color": Color("#e87a9a")}, "engaged": {"name": "Engaged", "from": 80, "of": "love", "color": Color("#e0507a")}, "spouse": {"name": "Married", "from": 100, "of": "love", "color": Color("#d03060")}},
			"tastes": {"romantic": {"name": "Romantic", "color": Color("#e0507a"), "points": 10, "of": "love", "mood": "in_love", "words": "For me? Really?"}},
			"moods": {"in_love": {"name": "In love", "color": Color("#e87a9a"), "instead": "happy"}},
			"bag_kinds": {"love_gifts": {"name": "Love gifts", "color": Color("#e0507a")}}}},
		{"title": "Trust and fear", "note": "For stories with sides: whom do they trust, whom do they fear? A day without a word makes them forget a little.", "lists": {
			"feelings": {"trust": {"name": "Trust", "most": 100, "talk": 1}, "fear": {"name": "Fear", "most": 100, "fades": -1}},
			"friend_levels": {"wary": {"name": "Wary", "from": 0, "of": "trust"}, "open": {"name": "Open", "from": 40, "of": "trust"}, "loyal": {"name": "Loyal", "from": 80, "of": "trust"},
				"calm": {"name": "Calm", "from": 0, "of": "fear"}, "afraid": {"name": "Afraid", "from": 50, "of": "fear"}},
			"tastes": {"bribe": {"name": "Takes as a bribe", "color": Color("#8a7f5a"), "points": 5, "of": "trust", "mood": "surprised", "words": "Nobody has to know about this."}},
			"moods": {"scared": {"name": "Scared", "color": Color("#7a8fb0"), "instead": "worried", "speed": 140.0, "pitch": 115.0, "shake": 2.0}}}},
		{"title": "Finer tastes", "note": "Two more: a favorite thing that is worth very much, and things they give back at once.", "lists": {
			"tastes": {"favorite": {"name": "Favorite", "color": Color("#c48ad0"), "points": 30, "mood": "surprised", "words": "How did you know? I have wanted this for years!"},
				"refuses": {"name": "Gives it back", "color": Color("#8f8f8f"), "points": 0, "mood": "normal", "words": "That is kind, but please keep it.", "refuse": true}}}},
		{"title": "Festivals", "note": "Four special dates, one in each season. Give a character a plan for one: Day tab > Special dates.", "lists": {
			"special_dates": {"flower_festival": {"name": "Flower festival", "season": "spring", "day": 14, "about": "Everybody dances in the meadow."}, "summer_night": {"name": "Summer night", "season": "summer", "day": 21, "about": "Lanterns on the water."},
				"harvest_feast": {"name": "Harvest feast", "season": "autumn", "day": 20, "days": 2, "about": "Two days of food."}, "winter_star": {"name": "Winter star", "season": "winter", "day": 25, "about": "Everybody gives somebody a gift."}},
			"outfits": {"dance": {"name": "Dance clothes"}}}},
		{"title": "Jobs in a village", "note": "Kinds of characters and what they do during the day.", "lists": {
			"character_kinds": {"farmers": {"name": "Farmers", "color": Color("#b5a05a")}, "craftsmen": {"name": "Craftspeople", "color": Color("#c4805a")}, "guards": {"name": "Guards", "color": Color("#7a8fb0")}, "children": {"name": "Children", "color": Color("#e8a0c0")}, "animals": {"name": "Animals", "color": Color("#a08a70"), "gifts": true, "mark": false}},
			"ways_to_be": {"sleeps": {"name": "sleeps", "talk": false, "gift": false, "doing": "is asleep"}, "patrols": {"name": "patrols", "wander": 220.0, "gift": false}, "plays": {"name": "plays", "wander": 120.0, "doing": "plays"}, "sells": {"name": "sells things", "gift": false}}}},
	]
