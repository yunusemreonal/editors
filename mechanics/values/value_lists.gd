@tool
class_name ValueLists
## Lists behind conditions and changes. They are only the beginning: change, add and delete in the Definitions
## of every editor that uses them. In the texts: {name} the value, {amount}, {signed} the amount with + or −, {most} the second amount.

const COMPARES := {
	"file": "value_compares", "title": "Conditions: comparing", "used_in": [["ValueCheck", "compare"]], "least": 1,
	"about": "What a condition can ask about a number. Several names for the same comparison are fine.",
	"first": {
		"at_least": {"name": "at least", "how": "least", "text": "{name} at least {amount}"},
		"at_most": {"name": "at most", "how": "most", "text": "{name} at most {amount}"},
		"equal": {"name": "exactly", "how": "equal", "text": "{name} exactly {amount}"},
		"not_equal": {"name": "not", "how": "other", "text": "{name} not {amount}"},
		"more": {"name": "more than", "how": "more", "text": "{name} more than {amount}"},
		"less": {"name": "less than", "how": "less", "text": "{name} less than {amount}"},
		"between": {"name": "between", "how": "between", "text": "{name} from {amount} to {most}"},
		"every": {"name": "every", "how": "every", "text": "{name}: every {amount}."},
	},
	"columns": [
		{"key": "how", "title": "Holds if the value is", "type": "choice", "start": "least",
			"options": {"least": "The amount or more", "most": "The amount or less", "equal": "Exactly the amount", "other": "Something else", "more": "More than the amount", "less": "Less than the amount",
				"between": "Between two amounts", "every": "A multiple of the amount (every 7th day)"}},
		{"key": "text", "title": "In words", "type": "text", "start": "{name} {amount}", "tip": "{name}, {amount}, {most}"},
	],
}

const ACTIONS := {
	"file": "value_actions", "title": "Changes: what happens to a value", "used_in": [["ValueChange", "action"], ["ItemRoll", "action"]], "least": 1,
	"about": "What a change can do to a number.",
	"first": {
		"add": {"name": "add", "how": "add", "text": "{signed} {name}"},
		"multiply": {"name": "multiply by", "how": "multiply", "text": "{name} ×{amount}"},
		"set": {"name": "set to", "how": "set", "text": "{name} = {amount}"},
		"take": {"name": "take away", "how": "take", "text": "−{amount} {name}"},
		"raise": {"name": "raise to at least", "how": "raise", "text": "{name} at least {amount}"},
		"lower": {"name": "lower to at most", "how": "lower", "text": "{name} at most {amount}"},
		"chance": {"name": "add by chance", "how": "chance", "text": "+{amount} to {most} {name}"},
	},
	"columns": [
		{"key": "how", "title": "Does", "type": "choice", "start": "add",
			"options": {"add": "Adds the amount", "take": "Takes the amount away", "multiply": "Multiplies by the amount", "divide": "Divides by the amount", "set": "Sets it to the amount",
				"raise": "Raises it to the amount if it is lower", "lower": "Lowers it to the amount if it is higher", "chance": "Adds something between two amounts"}},
		{"key": "text", "title": "In words", "type": "text", "start": "{name} {amount}", "tip": "{name}, {amount}, {signed}, {most}"},
	],
}

## What conditions can look at besides the variables. The key is written before the name: "seen:tom_first".
const PLACES := {
	"file": "value_places", "title": "What conditions can look at", "fixed": true, "used_in": [],
	"about": "Groups in the list of values. What you never use can be taken out of the list.",
	"first": {
		"value": {"name": "Values"}, "item": {"name": "Items the player has"}, "now": {"name": "Today"}, "seen": {"name": "Conversations already had"},
		"times": {"name": "How often a conversation was had"}, "place": {"name": "Where somebody is"}, "way": {"name": "What somebody does there"}, "level": {"name": "What somebody thinks of the player"},
		"talked": {"name": "Talked to today"}, "gift": {"name": "Had a gift today"},
	},
	"columns": [{"key": "shown", "title": "In the list", "type": "flag", "start": true}],
}


## What a record of ACTIONS does: "add", "take", "multiply"...
static func does(action: String) -> String:
	return MadeLists.value(ACTIONS, action, "how")
