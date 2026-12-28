@tool
extends RefCounted
## Ready-made packs for Enemies > Definitions > Templates: groups of enemies that belong together, and more records for the lists.

const Recipes = preload("enemy_recipes.gd")
const FIGURES := "res://addons/battle_rows/figures/"

## title -> {note, family, foes: [[file, name, role, figure, kind of damage, picture color], ...]}
const PACKS := {
	"Crypt": {"note": "The dead do not rest: four kinds and their master, who calls them.", "family": "undead", "foes": [
		["skeleton", "Skeleton", "fighter", "skeleton", "", Color.WHITE], ["bone_archer", "Bone Archer", "shooter", "bone_archer", "", Color.WHITE],
		["ghost", "Ghost", "ghost", "ghost", "Ice", Color.WHITE], ["crypt_knight", "Crypt Knight", "shield", "knight", "", Color("#c9d6c4")],
		["necromancer", "Necromancer", "caller", "necromancer", "Poison", Color.WHITE]]},
	"Goblin camp": {"note": "Many weak ones, somebody who heals them, and somebody who hits hard.", "family": "people", "foes": [
		["goblin", "Goblin", "fodder", "goblin", "", Color.WHITE], ["goblin_fighter", "Goblin Fighter", "fighter", "goblin", "", Color("#ffd9a8")],
		["goblin_shaman", "Goblin Shaman", "healer", "shaman", "", Color.WHITE], ["camp_wolf", "Camp Wolf", "runner", "wolf", "", Color.WHITE]]},
	"Wild wood": {"note": "Animals and plants. Some jump, some stand still, some fall apart.", "family": "beasts", "foes": [
		["wolf", "Wolf", "runner", "wolf", "", Color.WHITE], ["cave_spider", "Cave Spider", "jumper", "spider", "Poison", Color.WHITE],
		["biting_plant", "Biting Plant", "tower", "plant", "Poison", Color.WHITE], ["pumpkin_man", "Pumpkin Man", "fighter", "mushroom", "", Color.WHITE]]},
	"Fire depths": {"note": "Imps, beetles that explode, a golem, and a king with two faces.", "family": "", "foes": [
		["flying_imp", "Flying Imp", "shooter", "imp", "Fire", Color.WHITE], ["bomb_beetle", "Bomb Beetle", "bomber", "bomb_bug", "Fire", Color.WHITE],
		["lava_golem", "Lava Golem", "brute", "golem", "Fire", Color("#ffb08a")], ["demon_king", "Demon King", "boss", "demon_king", "Fire", Color.WHITE]]},
}

## Only records for the lists, no enemies: [title, note, lists]
const LISTS := [
	["More ranks", "A minion that falls at the first hit, a champion with a purple light, a small boss.", {"enemy_ranks": {
		"minion": {"name": "Minion", "health": 0.4, "damage": 0.75, "size": 0.85, "coins": 0.4, "bar": "none"},
		"champion": {"name": "Champion", "health": 3.0, "damage": 1.75, "size": 1.2, "coins": 5.0, "bar": "always", "glow": Color("#b06af0")},
		"mini_boss": {"name": "Small boss", "health": 1.0, "bar": "screen", "color": Color("#c98a3a")}}}],
	["Holy, dark and blood", "Three more kinds of damage: one goes through shields, one ignores armor, one makes burn.", {"damage_kinds": {
		"Holy": {"name": "Holy", "color": Color("#ffeebb"), "shield": false}, "Dark": {"name": "Dark", "color": Color("#a06ad0"), "armor": false},
		"Blood": {"name": "Blood", "color": Color("#d0405a"), "effect": "poisoned", "chance": 30.0}}}],
	["More moments", "Every fifth hit, the second hit it takes, and one that only your own code sets off.", {"power_moments": {
		"fifth_hit": {"name": "it hits for the fifth time", "you": "you hit for the fifth time", "on": "hits", "nth": 5},
		"hurt_twice": {"name": "it is hurt for the second time", "you": "you are hurt for the second time", "on": "hurt", "nth": 2},
		"signal": {"name": "the game tells it to", "you": "the game tells you to", "on": "code"}}}],
	["Guards on patrol", "Ways to wait for a game where one can sneak: they look only forward, and notice together.", {
		"enemy_idles": {"guards": {"name": "stands guard", "does": "turns", "view": 100.0, "from": 1.5, "to": 3.0}, "rounds": {"name": "makes its rounds", "does": "patrols", "far": 180.0, "view": 100.0, "from": 0.6, "to": 1.4, "speed": 0.55}, "naps": {"name": "naps", "does": "stands", "sight": 0.25, "sign": "z"}},
		"enemy_families": {"watch": {"name": "The watch", "color": Color("#6a86c0"), "helps": true}}}],
]


static func all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for title: String in PACKS:
		var names := PackedStringArray(PACKS[title]["foes"].map(func(row: Array) -> String: return row[1]))
		result.append({"title": title, "note": "%s\nEnemies: %s. Their numbers fit the ones you have." % [PACKS[title]["note"], ", ".join(names)], "make": make.bind(title), "lists": {}})
	for each: Array in LISTS:
		result.append({"title": each[0], "note": each[1], "lists": each[2]})
	return result


## Writes the enemies that are not there yet; returns how many.
static func make(title: String) -> int:
	var count := 0
	var like := Recipes.usual(EnemyDef.all())
	var helper := ""
	DirAccess.make_dir_recursive_absolute(EnemyDef.FOLDER)
	for row: Array in PACKS[title]["foes"]:
		var path: String = EnemyDef.FOLDER + row[0] + ".tres"
		helper = helper if helper else row[0]
		if ResourceLoader.exists(path) or not MadeLists.has(EnemyLists.ROLES, row[2]):
			continue
		var made := Recipes.make(row[2], row[1], like, helper, row[4])
		made.family = PACKS[title]["family"] if MadeLists.has(EnemyLists.FAMILIES, PACKS[title]["family"]) else ""
		made.tint = row[5]
		made.picture = _picture(row[3], "")
		for attack: EnemyAttack in made.attacks:
			attack.ready_picture = _picture(row[3], "_ready")
			attack.hit_picture = _picture(row[3], "_hit")
		ResourceSaver.save(made, path)
		made.take_over_path(path)
		count += 1
	return count


static func _picture(figure: String, pose: String) -> Texture2D:
	var path := FIGURES + figure + pose + ".svg"
	return load(path) if ResourceLoader.exists(path) else null
