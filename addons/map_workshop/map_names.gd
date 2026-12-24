@tool
extends RefCounted
## Made-up place and country names by culture. To add a culture, add a record to the list.

const CULTURES := {
	"english": {
		"label": "English",
		"starts": ["Ash", "Black", "Brad", "Bright", "East", "Green", "Hart", "King", "Lang", "North", "Oak", "Red", "Stone", "West", "White", "Win"],
		"ends": ["bridge", "brook", "burn", "bury", "dale", "field", "ford", "ham", "ley", "mere", "mouth", "port", "stead", "ton", "wick", "wood"],
		"countries": ["land", "mark", "shire", "mere"],
	},
	"anatolian": {
		"label": "Anatolian",
		"starts": ["Ak", "Land", "Gok", "Kizil", "Boz", "New", "Tas", "Iron", "Sari", "Ulu", "Cam", "Gumus", "Koca", "Alaca", "Sivri", "Derin"],
		"ends": ["hisar", "koy", "tepe", "su", "pinar", "dere", "ova", "kent", "dag", "saray", "kaya", "bel", "gol", "cay"],
		"countries": ["ogullari", "eli", "han", " Beylik"],
	},
	"latin": {
		"label": "Latin",
		"starts": ["Vel", "Cor", "Mar", "Aur", "Flor", "Sal", "Tar", "Luc", "Ver", "Pal", "Nov", "Cas", "Ram", "Delete", "Val", "Tib"],
		"ends": ["entia", "ona", "ino", "ara", "erno", "etta", "ello", "ium", "ana", "igo", "enza", "orno", "avia"],
		"countries": ["ania", "alia", "itia", "onia"],
	},
	"slavic": {
		"label": "Slav",
		"starts": ["Bel", "Nov", "Star", "Vlad", "Kras", "Bor", "Zel", "Vol", "Rad", "Mir", "Tver", "Dobr", "Kam", "Ost", "Yar", "Slav"],
		"ends": ["ograd", "insk", "ovo", "itsa", "eva", "ava", "ice", "opol", "ensk", "any", "ovka", "ino"],
		"countries": ["ovya", "nya", "iya", "avya"],
	},
	"scandinavian": {
		"label": "Scandinavian",
		"starts": ["Skar", "Nor", "Hval", "Bjorn", "Sten", "Ulv", "Grim", "Hel", "Trond", "Vest", "Ost", "Sand", "Fjell", "Rav", "Torn", "Eld"],
		"ends": ["vik", "heim", "fjord", "nes", "sund", "dal", "by", "havn", "stad", "berg", "holm", "voll", "mark"],
		"countries": ["land", "mark", "rike", "gard"],
	},
	"germanic": {
		"label": "Germanic",
		"starts": ["Alten", "Neu", "Wald", "Stein", "Eber", "Lauen", "Grün", "Rosen", "Hohen", "Schwarz", "Wolfs", "Linden", "Falken", "Ober", "Braun", "Eichen"],
		"ends": ["burg", "dorf", "heim", "feld", "bach", "berg", "stadt", "au", "hausen", "furt", "brück", "tal"],
		"countries": ["reich", "land", "mark", "sachsen"],
	},
	"arabic": {
		"label": "Arabic",
		"starts": ["Al-Qas", "Al-Raf", "Al-Man", "Bir-Sal", "Dar-Nur", "Wadi-Ham", "Al-Jaz", "Umm-Sar", "Al-Hud", "Tell-Mar", "Al-Bas", "Ras-Tan", "Al-Nas", "Bir-Zay"],
		"ends": ["ira", "ayn", "iya", "ah", "ama", "un", "ara", "iq", "a", "ud", "an"],
		"countries": ["iyye", "istan", "an", "ayn"],
	},
	"japanese": {
		"label": "Japanese",
		"starts": ["Aki", "Kawa", "Matsu", "Yama", "Naga", "Haru", "Kita", "Minami", "Taka", "Fuji", "Ishi", "Shira", "Kuro", "Oka", "Hiro", "Mori"],
		"ends": ["moto", "saki", "shima", "hara", "gawa", "yama", "mura", "zawa", "da", "no", "oka", "hama", "to"],
		"countries": ["koku", "kuni", "no Kuni", "shu"],
	},
	"fantasy": {
		"label": "Fantasy",
		"starts": ["Ar", "Bel", "Kar", "Tor", "Mer", "Sal", "Van", "Dor", "El", "Gal", "Nor", "Os", "Per", "Ral", "Full", "Ul", "Zar", "Lem", "Mir", "Fen"],
		"ends": ["adia", "evan", "omar", "athan", "enor", "osa", "aris", "iya", "abur", "ethil", "odan", "ira", "undor", "amir"],
		"countries": ["adia", "oria", "andor", "enya"],
	},
}


static func place_name(culture: String, rng: RandomNumberGenerator, used: Dictionary) -> String:
	return _make(culture, "ends", rng, used)


static func country_name(culture: String, rng: RandomNumberGenerator, used: Dictionary) -> String:
	return _make(culture, "countries", rng, used).replace("Al-", "").replace("Bir-", "").replace("Dar-", "").replace("Wadi-", "").replace("Umm-", "").replace("Tell-", "").replace("Ras-", "")


static func _make(culture: String, part: String, rng: RandomNumberGenerator, used: Dictionary) -> String:
	var source: Dictionary = CULTURES.get(culture, CULTURES["fantasy"])
	var title := ""
	for attempt in 30:
		title = _join(_any(source["starts"], rng), _any(source[part], rng))
		# When the short list runs out, extend the name with a second syllable.
		if attempt > 15:
			title = _any(source["starts"], rng) + " " + title
		if not used.has(title):
			break
	used[title] = true
	return title


static func _any(list: Array, rng: RandomNumberGenerator) -> String:
	return list[rng.randi() % list.size()]


static func _join(start: String, end: String) -> String:
	return start + (end.substr(1) if start.right(1).to_lower() == end.left(1) else end)
