@tool
extends RefCounted
## How an item that is no weapon is made out of a few wishes: what it begins as, how strong, what else it does.
## The New other item page uses it. Everything it makes can be changed by hand afterwards.

const Lists = preload("weapon_lists.gd")
const Others = preload("other_lists.gd")
const Recipes = preload("weapon_recipes.gd")
const Series = preload("series_page.gd")
const Shapes = preload("res://addons/ui_kit/icon_shapes.gd")


static func of(start: String, column: String) -> Variant:
	return MadeLists.value(Others.STARTS, start, column)


static func starts() -> Array:
	return MadeLists.records(Others.STARTS).keys()


static func start() -> Dictionary:
	return {"start": starts()[0], "rarity": MadeLists.records(ItemLists.RARITIES).keys()[0], "strength": 1.0, "damage": "", "extras": [], "levels": "", "rolls": [], "price": 0, "name": "", "look": {}}


## A wish as it was kept in an item, with everything that was taken out of the lists since then replaced.
static func known(wish: Dictionary) -> Dictionary:
	var result := start().merged(wish.duplicate(true), true)
	if not MadeLists.has(Others.STARTS, result["start"]):
		result["start"] = starts()[0]
	if not MadeLists.has(ItemLists.RARITIES, result["rarity"]):
		result["rarity"] = start()["rarity"]
	if not MadeLists.has(Lists.LEVEL_PLANS, result["levels"]):
		result["levels"] = ""
	result["rolls"] = result["rolls"].filter(func(key: String) -> bool: return MadeLists.has(Lists.ROLL_STARTS, key))
	result["extras"] = result["extras"].filter(func(key: String) -> bool: return MadeLists.has(Lists.EXTRAS, key))
	return result


static func is_worn(start_key: String) -> bool:
	return str(of(start_key, "sort")).begins_with("worn:")


## Is there something the kind of damage does for it? It protects from it, or one of its powers hurts.
static func has_damage(start_key: String) -> bool:
	return of(start_key, "protects") > 0.0 or of(start_key, "values").get("powers", []).any(func(one: Dictionary) -> bool: return hurts(Others.unpack(FightPower.new(), one)))


static func hurts(power: FightPower) -> bool:
	return power.action() in [FightPower.Does.BLAST, FightPower.Does.SHOTS, FightPower.Does.CHAIN]


static func usual_strength(rarity: String) -> float:
	return MadeLists.value(ItemLists.RARITIES, rarity, "others")


static func usual_price(wish: Dictionary) -> int:
	var price: float = of(wish["start"], "price") * pow(maxf(wish["strength"], 0.01), Lists.rule("others_price"))
	return Lists.round_price(price) if price > 0.0 else 0


## put_sort: func(item, "worn:Ring"). hit: damage of one hit of the player, for powers that go by it.
static func make(wish: Dictionary, put_sort: Callable, hit := 1.0) -> GearItem:
	var all := known(wish)
	var item := Others.unpack(GearItem.new(), of(all["start"], "values")) as GearItem
	var ratio: float = all["strength"]
	for change in item.changes:
		if not Series.is_drawback(change):
			change.amount = Series.scaled(change, ratio)
	for power: FightPower in item.powers:
		if power.amount > 0:
			power.amount = maxi(roundi(power.amount * ratio), 1)
		if power.chance < 1.0:
			power.chance = clampf(snappedf(power.chance * sqrt(ratio), 0.01), 0.01, 1.0)
		if all["damage"] and hurts(power):
			power.kind = all["damage"]
	put_sort.call(item, of(all["start"], "sort"))
	item.name = all["name"]
	item.rarity = all["rarity"]
	var protects: float = of(all["start"], "protects")
	if protects > 0.0 and all["damage"]:
		item.resists[all["damage"]] = clampf(snappedf(protects * sqrt(ratio), 0.05), 0.05, 1.0)
	item.price = all["price"] if all["price"] > 0 else usual_price(all)
	if item.use == GearItem.Use.WORN:
		Recipes.add_values(item, all["extras"])
		Recipes.add_powers(item, all["extras"], hit, all["damage"])
		if all["levels"]:
			item.levels.assign(Lists.levels_from(all["levels"], item.price))
		if all["rolls"]:
			item.rolls.assign(all["rolls"].map(Lists.roll_from))
			item.rolls_from = 1
			item.rolls_to = 1
	item.text = of(all["start"], "about")
	var kept := all.duplicate(true)
	kept.erase("look")
	item.recipe = kept
	return item


# --- Name and picture ---------------------------------------------------------


static func name_for(wish: Dictionary, used: Array) -> String:
	var nouns: Array = of(wish["start"], "nouns")
	var made := ""
	for again in 30:
		var words: Array = of(wish["start"], "words")
		var material: String = wish["look"].get("material", "")
		if of(wish["start"], "made_of") and MadeLists.has(Lists.MATERIALS, material):
			words = [MadeLists.title(Lists.MATERIALS, material)]
		elif wish["damage"] and has_damage(wish["start"]):
			words = Recipes.damage_words(wish["damage"])
		made = Recipes.finished_name(str(words.pick_random()) if words else "", str(nouns.pick_random()) if nouns else MadeLists.title(Others.STARTS, wish["start"]), wish["rarity"], false)
		if not used.has(made):
			return made
	return made


## The settings of its picture for the Icon Maker; {} if it has a picture of its own.
static func look_for(start_key: String, damage: String, rarity: String) -> Dictionary:
	if of(start_key, "shape") == "":
		return {}
	var made := Shapes.start()
	made["shape"] = of(start_key, "shape")
	made["color"] = "#" + (of(start_key, "color") as Color).to_html(false)
	made["second"] = "#" + (of(start_key, "second") as Color).to_html(false)
	if of(start_key, "made_of"):
		var material := Recipes.one_of(MadeLists.value(ItemLists.RARITIES, rarity, "materials"), MadeLists.records(Lists.MATERIALS).keys())
		made.merge(paint_of(material), true)
	if damage and has_damage(start_key):
		made["second"] = "#" + BattleLists.color_of(damage).to_html(false)
	return made


static func paint_of(material: String) -> Dictionary:
	return {"material": material, "color": "#" + (MadeLists.value(Lists.MATERIALS, material, "color") as Color).to_html(false)}


# --- By chance ----------------------------------------------------------------


static func surprise(used: Array, start_key := "") -> Dictionary:
	var wish := start()
	wish["start"] = start_key if start_key else starts().pick_random()
	wish["rarity"] = Recipes.any_rarity()
	wish["strength"] = snappedf(usual_strength(wish["rarity"]) * randf_range(Lists.rule("spread_low"), Lists.rule("spread_high")), 0.05)
	var damages := MadeLists.records(BattleLists.DAMAGE).keys().filter(func(one: String) -> bool: return one != BattleLists.PLAIN)
	if has_damage(wish["start"]) and damages and (of(wish["start"], "protects") > 0.0 or randf() * 100.0 < MadeLists.value(ItemLists.RARITIES, wish["rarity"], "damage_often")):
		wish["damage"] = damages.pick_random()
	if is_worn(wish["start"]):
		var extras := MadeLists.records(Lists.EXTRAS).keys().filter(Recipes.is_extra_known)
		extras.shuffle()
		wish["extras"] = extras.slice(0, int(MadeLists.value(ItemLists.RARITIES, wish["rarity"], "extras")))
		if MadeLists.value(ItemLists.RARITIES, wish["rarity"], "improves"):
			wish["levels"] = Recipes.usual_plan("others")
	wish["look"] = look_for(wish["start"], wish["damage"], wish["rarity"])
	wish["name"] = name_for(wish, used)
	return wish
