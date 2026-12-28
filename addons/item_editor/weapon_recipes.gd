@tool
extends RefCounted
## How a whole weapon is made out of a few wishes: what kind, how strong, quick or heavy, which damage, what else it does.
## The New weapon page and Make a series use it. Everything it makes can be changed by hand afterwards.

const Drawer = preload("weapon_drawer.gd")
const Lists = preload("weapon_lists.gd")
const STAB := WeaponMove.Kind.STAB
const SHOT := WeaponMove.Kind.SHOT
const NOTHING := ""


## A column of a kind of weapon: of("Sword", "reach")
static func of(kind: String, column: String) -> Variant:
	return MadeLists.value(Lists.KINDS, kind, column)


static func kinds() -> Array:
	return MadeLists.records(Lists.KINDS).keys()


static func start() -> Dictionary:
	return {"kind": kinds()[0], "rarity": MadeLists.records(ItemLists.RARITIES).keys()[0], "strength": 7.0, "feel": 0.0, "reach": 1.0, "strikes": 3, "hold": NOTHING,
		"damage": "", "effect": "", "effect_chance": 0.25, "extras": [], "look": {}, "name": "", "levels": "", "rolls": [], "price": 0}


## A wish as it was kept in a weapon, with everything that was taken out of the lists since then replaced.
static func known(wish: Dictionary) -> Dictionary:
	var result := start().merged(wish.duplicate(true), true)
	if not MadeLists.has(Lists.KINDS, result["kind"]):
		result["kind"] = kinds()[0]
	if not MadeLists.has(Lists.HOLDS, result["hold"]):
		result["hold"] = NOTHING
	if result["levels"] is bool:
		result["levels"] = usual_plan("weapons") if result["levels"] else ""
	elif not MadeLists.has(Lists.LEVEL_PLANS, result["levels"]):
		result["levels"] = ""
	if result["rolls"] is bool:
		result["rolls"] = Lists.used_for(Lists.ROLL_STARTS, "weapons") if result["rolls"] else []
	result["rolls"] = result["rolls"].filter(func(key: String) -> bool: return MadeLists.has(Lists.ROLL_STARTS, key))
	result["extras"] = result["extras"].filter(func(key: String) -> bool: return MadeLists.has(Lists.EXTRAS, key))
	return result


## The plan of improvements for new "weapons" or "others".
static func usual_plan(what: String) -> String:
	var found := Lists.used_for(Lists.LEVEL_PLANS, what)
	return found[0] if found else ""


# --- What a weapon does -------------------------------------------------------


static func is_weapon(item: GearItem) -> bool:
	return item != null and item.is_weapon()


## Which kind a weapon most likely is, for a picture that fits it: by how it was made, its name, its moves.
static func guess_kind(item: GearItem) -> String:
	if MadeLists.has(Lists.KINDS, item.recipe.get("kind", "")):
		return item.recipe["kind"]
	var called := item.name.to_lower()
	var found := ""
	var longest := 0
	for kind: String in kinds():
		for noun: String in [MadeLists.title(Lists.KINDS, kind)] + of(kind, "nouns"):
			if called.contains(noun.to_lower()) and noun.length() > longest:
				found = kind
				longest = noun.length()
	if found:
		return found
	var moves := moves_of(item)
	var best := INF
	for kind: String in kinds():
		var theirs: Array = of(kind, "moves")
		var first := Lists.move_from(theirs[0] if theirs else {})
		var mine := moves[0] if moves else WeaponMove.new()
		var differs := absf(first.reach * of(kind, "reach") - mine.reach) + absf(first.damage - mine.damage)
		differs += (0.0 if first.kind == mine.kind else 10.0) + (0.0 if (first.turns > 0.0) == (mine.turns > 0.0) else 3.0)
		if differs < best:
			best = differs
			found = kind
	return found


static func moves_of(item: GearItem) -> Array[WeaponMove]:
	var result: Array[WeaponMove] = []
	for one in item.moves:
		if one is WeaponMove:
			result.append(one)
	return result


## Damage in a second against one enemy, with nothing else worn.
static func strength(item: GearItem, plain: Dictionary) -> float:
	return GearRules.round_of(GearRules.numbers(plain, [item]))["per_second"]


## Seconds of a strike on average, reach in pixels: what the map and the lists show.
static func facts(item: GearItem, plain: Dictionary) -> Dictionary:
	var numbers := GearRules.numbers(plain, [item])
	var whole := GearRules.round_of(numbers)
	var brain := HeroBrain.new(func(key: String) -> Variant: return numbers.get(key, HeroBrain.USUAL.get(key, 1)))
	var reach := 0.0
	var moves: Array = brain.kit.moves if brain.kit.moves else [brain.move]
	for one: WeaponMove in moves:
		reach = maxf(reach, brain.reach_of(one))
	return {"strength": whole["per_second"], "seconds": whole["seconds"] / whole["hits"], "reach": reach, "hit": whole["damage"] / whole["hits"]}


static func _change_of(item: GearItem, key: String) -> ValueChange:
	for change in item.changes:
		if change and change.value == key:
			return change
	return null


## Changes the damage until the weapon does this much in a second. Whole damage goes into sword_damage,
## the rest into the moves.
static func tune(item: GearItem, target: float, plain: Dictionary) -> void:
	var now := strength(item, plain)
	if now <= 0.0 or target <= 0.0:
		return
	var moves := moves_of(item)
	var change := _change_of(item, "sword_damage")
	if change == null or change.how() == "add":
		var before := roundi(change.amount) if change else 0
		var base := float(plain.get("sword_damage", 1))
		var more := maxi(roundi((base + before) * target / now - base), mini(before, 0))
		if moves.is_empty():
			more = maxi(more, 1 - roundi(base))
		if change == null and more != 0:
			change = ValueChange.new()
			change.value = "sword_damage"
			item.changes.insert(0, change)
		if change:
			change.amount = more
			if more == 0:
				item.changes.erase(change)
	elif moves.is_empty():
		change.amount = snappedf(change.amount * target / now, 0.05)
	if moves.is_empty():
		return
	var times := target / maxf(strength(item, plain), 0.01)
	for one in moves + ([item.charged] if item.charged else []):
		one.damage = maxf(snappedf(one.damage * times, 0.05), 0.05)


## Does it shoot? Whoever stands far away is safer, so such weapons do less damage.
static func is_far(item: GearItem) -> bool:
	var moves := moves_of(item)
	return not moves.is_empty() and moves[0].kind == SHOT


static func shoots(kind: String) -> bool:
	var moves: Array = of(kind, "moves")
	return not moves.is_empty() and moves[0].get("kind", WeaponMove.Kind.SWING) == SHOT


## What weapons of this rarity usually do in a second; never less than those of the rarity before.
static func usual_strength(rarity: String, rarities: Array, weapons: Array, plain: Dictionary, far := false) -> float:
	var bare: float = GearRules.round_of(plain.merged({"kit": null}, true))["per_second"] * (Lists.rule("far") if far else 1.0)
	var result := bare * Lists.rule("first_strength")
	for one: String in rarities:
		var found := PackedFloat32Array()
		for item: GearItem in weapons:
			if item.rarity == one:
				found.append(strength(item, plain) * ((Lists.rule("far") if far else 1.0) / (Lists.rule("far") if is_far(item) else 1.0)))
		result *= float(MadeLists.value(ItemLists.RARITIES, one, "stronger")) if one != rarities[0] else 1.0
		if found:
			found.sort()
			result = maxf(result, found[found.size() / 2])
		if one == rarity:
			break
	return snappedf(result, 0.1)


## What a weapon this strong costs, going by the other weapons of its rarity.
static func usual_price(target: float, far: bool, rarity: String, rarities: Array, weapons: Array, plain: Dictionary) -> int:
	var price := Lists.rule("first_price")
	for one: String in rarities:
		var found := PackedFloat32Array()
		for item: GearItem in weapons:
			if item.rarity == one and item.price > 0:
				found.append(item.price)
		if one != rarities[0]:
			price *= MadeLists.value(ItemLists.RARITIES, one, "dearer")
		if found:
			found.sort()
			price = found[found.size() / 2]
		if one == rarity:
			break
	return round_price(price * pow(target / usual_strength(rarity, rarities, weapons, plain, far), Lists.rule("price_power")))


static func round_price(price: float) -> int:
	return Lists.round_price(price)


# --- Making it ----------------------------------------------------------------


## One of the moves of the lists as it is, for the library of moves.
static func ready_made(settings: Dictionary, reach := 1.0) -> WeaponMove:
	var made := Lists.move_from(settings)
	if made.kind != SHOT:
		made.reach = snappedf(made.reach * reach, 0.05)
	return made


## The effects that belong to a kind of damage.
static func effects_of(damage: String) -> Array:
	var result := []
	for key: String in MadeLists.value(BattleLists.DAMAGE, damage, "effects"):
		if EffectDef.read(key):
			result.append(key)
	var all := EffectDef.all()
	for key in all:
		if damage and all[key].kind == damage and not result.has(key):
			result.append(key)
	return result


## The strikes, not yet as strong as they should be.
static func moves_for(wish: Dictionary) -> Array[WeaponMove]:
	var moves: Array = of(wish["kind"], "moves")
	var last: Dictionary = of(wish["kind"], "last")
	var result: Array[WeaponMove] = []
	var count := clampi(wish["strikes"], 1, maxi(roundi(Lists.rule("most_strikes")), 1))
	for i in count:
		var settings: Dictionary = last if last and i == count - 1 and count > 1 else moves[i % moves.size()] if moves else {}
		result.append(_shaped(Lists.move_from(settings), wish))
	return result


## Quicker or heavier than usual, longer or shorter, with its effect and its picture.
static func _shaped(move: WeaponMove, wish: Dictionary, is_charged := false) -> WeaponMove:
	var kind: String = wish["kind"]
	# The kind has its own feel already; only what differs from it changes the times.
	var slower := pow(maxf(Lists.rule("heavier"), 1.0), float(wish["feel"]) - float(of(kind, "feel")))
	var reach: float = float(of(kind, "reach")) * float(wish["reach"])
	move.time = snappedf(maxf(move.time * sqrt(slower), 0.2), 0.05)
	move.rest = snappedf(move.rest * slower, 0.05)
	move.ready = snappedf(move.ready * slower, 0.01)
	move.damage = move.damage * slower
	move.push = snappedf(move.push * sqrt(slower), 0.05)
	if move.kind == SHOT:
		move.shot_reach = snappedf(move.shot_reach * reach, 10.0)
		var picture := MadeLists.picture(Lists.KINDS, kind, "shot")
		if of(kind, "magic") and wish["damage"] and MadeLists.picture(BattleLists.DAMAGE, wish["damage"], "shot"):
			picture = MadeLists.picture(BattleLists.DAMAGE, wish["damage"], "shot")
		if picture:
			move.shot_picture = picture
	else:
		move.reach = snappedf(move.reach * reach, 0.05)
	if wish["effect"]:
		move.effect = wish["effect"]
		move.effect_chance = 1.0 if is_charged else wish["effect_chance"]
	return move


## plain: the numbers of the player. weapons: the others, for the price.
static func make(wish: Dictionary, plain: Dictionary, weapons: Array) -> GearItem:
	var all := known(wish)
	var item := GearItem.new()
	item.name = all["name"]
	item.slot = all.get("slot", ItemLists.weapon_place())
	item.rarity = all["rarity"]
	item.damage_kind = all["damage"]
	item.moves.assign(moves_for(all))
	if all["hold"] != NOTHING:
		item.charged = _shaped(Lists.move_from(MadeLists.value(Lists.HOLDS, all["hold"], "move")), all, true)
		item.charge_time = snappedf(Lists.rule("hold_time") * pow(maxf(Lists.rule("hold_heavier"), 1.0), float(all["feel"])), 0.05)
	add_values(item, all["extras"])
	tune(item, all["strength"], plain)
	var hit: float = facts(item, plain)["hit"]
	add_powers(item, all["extras"], hit, all["damage"])
	item.price = all["price"] if all["price"] > 0 else usual_price(all["strength"], shoots(all["kind"]), all["rarity"], MadeLists.records(ItemLists.RARITIES).keys(), weapons, plain)
	item.text = text_for(all)
	if all["levels"]:
		item.levels.assign(Lists.levels_from(all["levels"], item.price))
	if all["rolls"]:
		item.rolls.assign(all["rolls"].map(Lists.roll_from))
		item.rolls_from = 1
		item.rolls_to = 1
	var kept := all.duplicate(true)
	kept.erase("look")
	item.recipe = kept
	return item


## The extras that are values.
static func add_values(item: GearItem, extras: Array) -> void:
	for one: String in extras:
		if MadeLists.value(Lists.EXTRAS, one, "does") == "value":
			item.changes.append(Lists.change_of(MadeLists.value(Lists.EXTRAS, one, "value"), MadeLists.value(Lists.EXTRAS, one, "action"), MadeLists.value(Lists.EXTRAS, one, "amount")))


## The extras that are powers. hit: damage of one hit of the weapon.
static func add_powers(item: GearItem, extras: Array, hit: float, damage: String) -> void:
	for one: String in extras:
		var settings: Dictionary = MadeLists.value(Lists.EXTRAS, one, "power")
		if MadeLists.value(Lists.EXTRAS, one, "does") != "power" or not is_extra_known(one):
			continue
		var power := Lists.power_from(settings)
		var share: float = MadeLists.value(Lists.EXTRAS, one, "share")
		if share > 0.0:
			power.amount = maxi(roundi(hit * share), 1)
			power.kind = damage
		item.powers.append(power)


## Is there everything it needs? Its effect may have been deleted.
static func is_extra_known(extra: String) -> bool:
	if MadeLists.value(Lists.EXTRAS, extra, "does") == "value":
		return MadeLists.value(Lists.EXTRAS, extra, "value") != ""
	var effect: String = MadeLists.value(Lists.EXTRAS, extra, "power").get("effect", "")
	return effect == "" or EffectDef.read(effect) != null


## What the player reads: only what is true.
static func text_for(wish: Dictionary) -> String:
	var parts := PackedStringArray()
	if of(wish["kind"], "about"):
		parts.append(of(wish["kind"], "about"))
	var effect := EffectDef.read(wish["effect"]) if wish["effect"] else null
	if effect:
		parts.append("%s enemies %s." % ["Every hit leaves" if wish["effect_chance"] >= 1.0 else "Some hits leave", effect.name.to_lower()])
	elif wish["damage"]:
		parts.append("%s damage." % BattleLists.damage_name(wish["damage"]))
	return " ".join(parts)


# --- Names --------------------------------------------------------------------


## Words for a kind of damage; its name if there are no others.
static func damage_words(damage: String) -> Array:
	var words: Array = MadeLists.value(BattleLists.DAMAGE, damage, "words")
	return words if words else [BattleLists.damage_name(damage)]


static func name_for(wish: Dictionary, used: Array) -> String:
	var kind: String = wish["kind"]
	var made := ""
	for again in 30:
		var nouns: Array = of(kind, "nouns") if of(kind, "nouns") else [MadeLists.title(Lists.KINDS, kind)]
		var words := []
		if wish["damage"]:
			words = damage_words(wish["damage"])
		else:
			var material: String = wish["look"].get("material", "")
			words = [MadeLists.title(Lists.MATERIALS, material)] if MadeLists.has(Lists.MATERIALS, material) else []
			var differs: float = wish["feel"] - of(kind, "feel")
			if absf(differs) > Lists.rule("word_from"):
				words = words + Lists.words("quick" if differs < 0.0 else "heavy")
		made = finished_name(str(words.pick_random()) if words else "", nouns.pick_random(), wish["rarity"])
		if not used.has(made):
			return made
	return made


## Now and then one grand word, or "of the ..."; the rarity says how often.
static func finished_name(word: String, noun: String, rarity: String, may_be_grand := true) -> String:
	var chance := func(column: String) -> bool: return randf() * 100.0 < MadeLists.value(ItemLists.RARITIES, rarity, column)
	if may_be_grand and chance.call("grand_often") and Lists.words("first") and Lists.words("second"):
		return str(Lists.words("first").pick_random()) + str(Lists.words("second").pick_random())
	var made := ("%s %s" % [word, noun]).strip_edges()
	if chance.call("title_often") and Lists.words("title"):
		made += " of the %s" % Lists.words("title").pick_random()
	return made


# --- By chance ----------------------------------------------------------------


## One of the ticked ones that are still there; of all if there are none.
static func one_of(ticked: Array, all: Array) -> String:
	var there := ticked.filter(func(key: String) -> bool: return key in all)
	var from := there if there else all
	return from.pick_random() if from else ""


static func light_of(damage: String) -> String:
	var light: String = MadeLists.value(BattleLists.DAMAGE, damage, "light") if damage else "light_none"
	return light if MadeLists.has(Lists.PARTS, light) else Lists.parts("light")[0]


## glow: color of the kind of damage.
static func look_for(kind: String, damage: String, rarity: String, glow: Color, keep := {}) -> Dictionary:
	var may := func(column: String) -> bool: return randf() * 100.0 < MadeLists.value(ItemLists.RARITIES, rarity, column)
	var one := func(column: String, layer: String) -> String: return one_of(MadeLists.value(ItemLists.RARITIES, rarity, column), Lists.parts(layer))
	var material := one_of(MadeLists.value(ItemLists.RARITIES, rarity, "materials"), MadeLists.records(Lists.MATERIALS).keys())
	var light := light_of("")
	if damage and may.call("light_often"):
		light = light_of(damage)
	elif damage == "" and may.call("glow_often"):
		light = one_of(["light_glow"], Lists.parts("light"))
	var gems: Array = Lists.colors("gems")
	var grips: Array = Lists.colors("grips")
	var between := func(column: String) -> float: return snappedf(randf_range(of(kind, column + "_from"), of(kind, column + "_to")), 0.01)
	var heads := Lists.heads_of(kind)
	var made := {
		"family": of(kind, "family"), "head": heads.pick_random() if heads else "", "long": between.call("long"), "wide": between.call("wide"),
		"guard": one.call("guards", "guard"), "pommel": one.call("pommels", "pommel"), "mark": one.call("marks", "mark"), "light": light,
		"grip": "#" + ((grips.pick_random() if grips else Color("#6b4226")) as Color).to_html(false),
		"glow": "#" + (glow if damage or gems.is_empty() else gems.pick_random() as Color).to_html(false),
	}
	return made.merged(Drawer.made_of(material)).merged(keep, true)


## What a kind usually looks like, for lists.
static func face_of(kind: String) -> Dictionary:
	var heads := Lists.heads_of(kind)
	return {"family": of(kind, "family"), "head": heads[0] if heads else "", "long": of(kind, "long_to"), "wide": of(kind, "wide_to")}


## One rarity by chance, as often as the list says.
static func any_rarity() -> String:
	var all := MadeLists.records(ItemLists.RARITIES).keys()
	var whole := 0.0
	for key: String in all:
		whole += MadeLists.value(ItemLists.RARITIES, key, "often")
	var at := randf() * whole
	for key: String in all:
		at -= MadeLists.value(ItemLists.RARITIES, key, "often")
		if at <= 0.0 and MadeLists.value(ItemLists.RARITIES, key, "often") > 0.0:
			return key
	return all[0]


## A whole weapon by chance. usual: [rarity, does it shoot] -> strength. colors: kind of damage -> color.
static func surprise(usual: Dictionary, colors: Dictionary, used: Array, kind := "") -> Dictionary:
	var wish := start()
	wish["kind"] = kind if kind else kinds().pick_random()
	wish["rarity"] = any_rarity()
	var says := func(column: String) -> Variant: return MadeLists.value(ItemLists.RARITIES, wish["rarity"], column)
	var may := func(column: String) -> bool: return randf() * 100.0 < says.call(column)
	var spread: float = Lists.rule("feel_spread")
	wish["strength"] = snappedf(usual[[wish["rarity"], shoots(wish["kind"])]] * randf_range(Lists.rule("spread_low"), Lists.rule("spread_high")), 0.1)
	wish["feel"] = clampf(snappedf(of(wish["kind"], "feel") + randf_range(-spread, spread), 0.1), -1.0, 1.0)
	wish["reach"] = snappedf(randf_range(Lists.rule("reach_low"), Lists.rule("reach_high")), 0.05)
	wish["strikes"] = clampi(int(of(wish["kind"], "strikes")) + randi_range(-1, 1), 1, maxi(roundi(Lists.rule("most_strikes")), 1))
	wish["hold"] = of(wish["kind"], "hold") if may.call("hold_often") else NOTHING
	var damages := colors.keys().filter(func(one: String) -> bool: return one != BattleLists.PLAIN)
	if damages and may.call("damage_often"):
		wish["damage"] = damages.pick_random()
		var fitting := effects_of(wish["damage"])
		if fitting and says.call("effect_often") > 0.0:
			wish["effect"] = fitting[0]
			wish["effect_chance"] = says.call("effect_often") / 100.0
	var extras := MadeLists.records(Lists.EXTRAS).keys().filter(is_extra_known)
	extras.shuffle()
	wish["extras"] = extras.slice(0, int(says.call("extras")))
	wish["levels"] = usual_plan("weapons") if says.call("improves") else ""
	wish["look"] = look_for(wish["kind"], wish["damage"], wish["rarity"], colors.get(wish["damage"], Color.WHITE))
	wish["name"] = name_for(wish, used)
	return wish
