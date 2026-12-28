@tool
extends RefCounted
## Figures put together from parts, as SVG. The parts are a list like every other one: Enemies > Definitions > Figures: parts.
## A part is drawn around its own (0, 0): bodies stand on it, everything else hangs on a point of the body or the head.

const FILE := "figure_parts"
## Back to front; the names are shown as headings.
const LAYERS := {"back": "Behind it", "legs": "Legs", "body": "Body", "pattern": "On the body", "head": "Head", "mouth": "Mouth", "eyes": "Eyes", "top": "On top", "hand": "In its hand", "other_hand": "In the other hand"}
const COLORS := {"main": "Body", "second": "Second color", "eyes": "Eyes", "metal": "Weapon", "ink": "Outline"}
## Where the figure stands in the picture, and how large the picture is before the edges are cut off.
const GROUND := Vector2(60, 100)
const PAPER := Vector2(120, 120)

const PARTS := {
	"file": FILE, "title": "Figures: parts",
	"about": "What the page Figures puts together. A drawing is SVG around (0, 0). Colors: {main} {dark} {light} {second} {eyes} {metal} {ink}, and {line} for the usual outline.",
	"first": {
		# Bodies: (0, 0) is the ground below them.
		"blob": {"name": "Blob", "layer": "body", "svg": '<path d="M-22-4Q-25-32 0-33T22-4q0 5-22 5T-22-4z" fill="{main}" {line}/><path d="M-14-19q3-7 9-8" stroke="{light}" stroke-width="3.5" fill="none" stroke-linecap="round"/>', "face_y": -15.0, "top_y": -32.0, "hand_x": 20.0, "hand_y": -10.0, "bottom_y": 0.0},
		"ball": {"name": "Ball", "layer": "body", "svg": '<circle cx="0" cy="-26" r="19" fill="{main}" {line}/><path d="M-12-33q3-6 9-7" stroke="{light}" stroke-width="3" fill="none" stroke-linecap="round"/>', "face_y": -28.0, "top_y": -44.0, "hand_x": 19.0, "hand_y": -22.0, "bottom_y": -9.0},
		"torso": {"name": "Upper body", "layer": "body", "svg": '<path d="M-14-33q14-8 28 0l3 20q-17 6-34 0z" fill="{main}" {line}/><path d="M-15-19h31" stroke="{second}" stroke-width="3.5"/>', "face_y": -26.0, "top_y": -36.0, "hand_x": 17.0, "hand_y": -22.0, "bottom_y": -14.0},
		"robe": {"name": "Robe", "layer": "body", "svg": '<path d="M-10-38q10-6 20 0l9 38q-19 6-38 0z" fill="{main}" {line}/><path d="M0-38v38" stroke="{dark}" stroke-width="2.5"/>', "face_y": -28.0, "top_y": -40.0, "hand_x": 15.0, "hand_y": -22.0, "bottom_y": 0.0},
		"block": {"name": "Block", "layer": "body", "svg": '<path d="M-20-37l9-6h20l11 7 2 29-6 5h-33l-5-5z" fill="{main}" {line}/><path d="M-20-37l10 4 20-1 10-2" stroke="{light}" stroke-width="2.5" fill="none"/>', "face_y": -24.0, "top_y": -42.0, "hand_x": 21.0, "hand_y": -20.0, "bottom_y": -4.0},
		"sheet": {"name": "Sheet", "layer": "body", "svg": '<path d="M-17-5V-28Q-17-47 0-47T17-28V-5l-6-4-5 6-6-6-6 6-5-6z" fill="{main}" {line}/>', "face_y": -30.0, "top_y": -46.0, "hand_x": 17.0, "hand_y": -20.0, "bottom_y": -8.0},
		"beast": {"name": "On four legs", "layer": "body", "svg": '<path d="M-28-24q2-9 14-9h20q18-1 18 9t-16 10h-24q-12 0-12-10z" fill="{main}" {line}/>', "face_x": 20.0, "face_y": -33.0, "top_x": 18.0, "top_y": -32.0, "hand_x": 24.0, "hand_y": -18.0, "bottom_y": -16.0},
		"worm": {"name": "Worm", "layer": "body", "svg": '<path d="M-24-2q-8-14 6-14 10 0 8-14 0-16 14-16t13 16q-1 28-24 28z" fill="{main}" {line}/><path d="M-6-14l10 6M-1-24l14 2" stroke="{dark}" stroke-width="2.5"/>', "face_x": 5.0, "face_y": -33.0, "top_x": 4.0, "top_y": -45.0, "hand_x": 15.0, "hand_y": -20.0, "bottom_y": 0.0},
		"egg": {"name": "Fat belly", "layer": "body", "svg": '<path d="M0-42q14 0 19 20t-19 21-19-21 19-20z" fill="{main}" {line}/><path d="M0-24q10 0 11 10t-11 10-11-10 11-10z" fill="{light}"/>', "face_y": -32.0, "top_y": -41.0, "hand_x": 19.0, "hand_y": -20.0, "bottom_y": -4.0},
		# Legs: (0, 0) is the bottom of the body.
		"two_legs": {"name": "Two legs", "layer": "legs", "svg": '<path d="M-11-3h8v{down}h-9zM3-3h8l1 {down}h-9z" fill="{second}" {line}/>'},
		"thin_legs": {"name": "Thin legs", "layer": "legs", "svg": '<path d="M-7-3v{down}h-5M7-3v{down}h5" fill="none" stroke="{ink}" stroke-width="3.5" stroke-linecap="round"/>'},
		"four_legs": {"name": "Four legs", "layer": "legs", "svg": '<path d="M-24-4h7v{down}h-7zM-13-4h7v{down}h-7zM6-4h7v{down}h-7zM16-4h7v{down}h-7z" fill="{dark}" {line}/>'},
		"spider_legs": {"name": "Spider legs", "layer": "legs", "svg": '<path d="M-12-8l-14-8-6 18M-12-4l-10-3-3 12M12-8l14-8 6 18M12-4l10-3 3 12" fill="none" stroke="{ink}" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round"/>'},
		"roots": {"name": "Roots", "layer": "legs", "svg": '<path d="M-12-6q-2 10-12 10M-4-4q0 8-4 10M4-4q0 8 4 10M12-6q2 10 12 10" fill="none" stroke="{dark}" stroke-width="5" stroke-linecap="round"/>'},
		# Behind: (0, 0) is the middle of the body.
		"bat_wings": {"name": "Bat wings", "layer": "back", "svg": '<path d="M-6 0q-10-20-32-14 6 8 2 14 8-2 10 6 8-6 20 2zM6 0q10-20 32-14-6 8-2 14-8-2-10 6-8-6-20 2z" fill="{second}" {line}/>'},
		"feather_wings": {"name": "Feather wings", "layer": "back", "svg": '<path d="M-6-2q-8-22-28-18 0 8 6 12-4 0-5 3 4 8 27 9zM6-2q8-22 28-18 0 8-6 12 4 0 5 3-4 8-27 9z" fill="{light}" {line}/>'},
		"cape": {"name": "Cape", "layer": "back", "svg": '<path d="M-13-14h26l10 34q-23 8-46 0z" fill="{second}" {line}/>'},
		"spikes": {"name": "Spikes", "layer": "back", "svg": '<path d="M-24 2l-8-6 9-4-5-9 10 1-1-11 10 6 5-10 6 9 10-7-1 11 10 0-5 9 9 5-9 5z" fill="{dark}" {line}/>'},
		"tail": {"name": "Tail", "layer": "back", "svg": '<path d="M-10 6q-24 6-26-10-1-8 6-8" fill="none" stroke="{ink}" stroke-width="8" stroke-linecap="round"/><path d="M-10 6q-24 6-26-10-1-8 6-8" fill="none" stroke="{main}" stroke-width="4" stroke-linecap="round"/>'},
		"shell": {"name": "Shell", "layer": "back", "svg": '<ellipse cx="0" cy="-2" rx="27" ry="24" fill="{second}" {line}/><path d="M-20-12l14 4 12-10M-22 6l16-2 8 16" stroke="{ink}" stroke-width="2" fill="none"/>'},
		# On the body: (0, 0) is its middle.
		"spots": {"name": "Spots", "layer": "pattern", "svg": '<circle cx="-10" cy="5" r="3.5" fill="{dark}"/><circle cx="9" cy="7" r="4.5" fill="{dark}"/><circle cx="13" cy="-4" r="2.5" fill="{dark}"/>'},
		"stripes": {"name": "Stripes", "layer": "pattern", "svg": '<path d="M-13 8l5-9M-3 11l4-9M8 9l4-9" stroke="{dark}" stroke-width="4" stroke-linecap="round"/>'},
		"belly": {"name": "Light belly", "layer": "pattern", "svg": '<ellipse cx="0" cy="8" rx="9" ry="7" fill="{light}"/>'},
		"cracks": {"name": "Cracks", "layer": "pattern", "svg": '<path d="M-14 0l6 5-3 6M10-6l-4 7 6 5-3 7" fill="none" stroke="{ink}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>'},
		"ribs": {"name": "Ribs", "layer": "pattern", "svg": '<path d="M0-8v18M-8-5q8 5 16 0M-8 1q8 5 16 0M-7 7q7 4 14 0" fill="none" stroke="{light}" stroke-width="3" stroke-linecap="round"/>'},
		"plate": {"name": "Armor plate", "layer": "pattern", "svg": '<path d="M-11-9q11 5 22 0l1 12q-12 9-24 0z" fill="{metal}" {line}/>'},
		"rune": {"name": "Glowing sign", "layer": "pattern", "svg": '<path d="M0-5l6 7-6 7-6-7z" fill="{eyes}" stroke="{ink}" stroke-width="1.5"/>'},
		# Heads: (0, 0) is the neck.
		"round_head": {"name": "Round head", "layer": "head", "svg": '<circle cx="0" cy="-10" r="12" fill="{light}" {line}/>', "face_y": -10.0, "top_y": -21.0},
		"skull": {"name": "Skull", "layer": "head", "svg": '<path d="M-12-13q0-11 12-11t12 11q0 6-4 8v5h-16v-5q-4-2-4-8z" fill="#efe9d8" {line}/><path d="M-3-3v3M1-3v3M4-3v3" stroke="{ink}" stroke-width="1.5"/>', "face_y": -12.0, "top_y": -23.0},
		"helmet": {"name": "Helmet", "layer": "head", "svg": '<path d="M-13 0v-13q1-12 13-12t13 12v13q-13 6-26 0z" fill="{metal}" {line}/><path d="M-9-13h18v6h-18z" fill="{ink}"/><path d="M0-25v-5" stroke="{second}" stroke-width="5" stroke-linecap="round"/>', "face_y": -10.0, "top_y": -25.0},
		"hood": {"name": "Hood", "layer": "head", "svg": '<path d="M-14 2q-2-28 14-29t14 29q-14 5-28 0z" fill="{second}" {line}/><ellipse cx="0" cy="-9" rx="8" ry="8" fill="{ink}"/>', "face_y": -9.0, "top_y": -26.0},
		"rock_head": {"name": "Stone head", "layer": "head", "svg": '<path d="M-12 0l-2-12 6-9h15l7 8-2 13z" fill="{main}" {line}/>', "face_y": -10.0, "top_y": -20.0},
		"wolf_head": {"name": "Animal head", "layer": "head", "svg": '<path d="M-11-14l-2-11 8 5h9l8-5-2 11 8 7-1 5q-14 7-23 1-6-3-5-13z" fill="{main}" {line}/><circle cx="17" cy="-6" r="2.5" fill="{ink}"/>', "face_x": 2.0, "face_y": -12.0, "top_y": -20.0},
		"pumpkin": {"name": "Pumpkin", "layer": "head", "svg": '<path d="M0-22q14-3 14 10T0 0t-14-12T0-22z" fill="{second}" {line}/><path d="M-5-20q-4 9 0 19M5-20q4 9 0 19" stroke="{ink}" stroke-width="1.5" fill="none" opacity=".5"/><path d="M0-22l2-6" stroke="{dark}" stroke-width="4" stroke-linecap="round"/>', "face_y": -12.0, "top_y": -23.0},
		# Eyes and mouths: (0, 0) is the middle of the face.
		"dots": {"name": "Dots", "layer": "eyes", "svg": '<circle cx="-6" cy="0" r="2.8" fill="{ink}"/><circle cx="6" cy="0" r="2.8" fill="{ink}"/>'},
		"glowing": {"name": "Glowing", "layer": "eyes", "svg": '<circle cx="-5" cy="0" r="2.6" fill="{eyes}"/><circle cx="5" cy="0" r="2.6" fill="{eyes}"/>'},
		"white": {"name": "White", "layer": "eyes", "svg": '<circle cx="-6" cy="0" r="4.5" fill="#fff" stroke="{ink}" stroke-width="1.8"/><circle cx="6" cy="0" r="4.5" fill="#fff" stroke="{ink}" stroke-width="1.8"/><circle cx="-5" cy="1" r="1.9" fill="{ink}"/><circle cx="7" cy="1" r="1.9" fill="{ink}"/>'},
		"angry": {"name": "Angry", "layer": "eyes", "svg": '<path d="M-10-4l8 4-2 4-6-1zM10-4l-8 4 2 4 6-1z" fill="{eyes}" stroke="{ink}" stroke-width="1.8" stroke-linejoin="round"/>'},
		"one_eye": {"name": "One large", "layer": "eyes", "svg": '<circle cx="0" cy="-1" r="7.5" fill="#fff" {line}/><circle cx="1" cy="0" r="3.4" fill="{eyes}"/><circle cx="1" cy="0" r="1.6" fill="{ink}"/>'},
		"three_eyes": {"name": "Three", "layer": "eyes", "svg": '<circle cx="-7" cy="1" r="2.8" fill="{eyes}"/><circle cx="7" cy="1" r="2.8" fill="{eyes}"/><circle cx="0" cy="-5" r="2.8" fill="{eyes}"/>'},
		"many_eyes": {"name": "Many", "layer": "eyes", "svg": '<circle cx="-8" cy="1" r="2.2" fill="{eyes}"/><circle cx="8" cy="1" r="2.2" fill="{eyes}"/><circle cx="-3" cy="-1" r="3" fill="{eyes}"/><circle cx="4" cy="-1" r="3" fill="{eyes}"/><circle cx="-6" cy="-5" r="1.8" fill="{eyes}"/><circle cx="7" cy="-5" r="1.8" fill="{eyes}"/>'},
		"holes": {"name": "Empty holes", "layer": "eyes", "svg": '<ellipse cx="-5" cy="0" rx="3.4" ry="4" fill="{ink}"/><ellipse cx="5" cy="0" rx="3.4" ry="4" fill="{ink}"/><circle cx="-5" cy="1" r="1.2" fill="{eyes}"/><circle cx="5" cy="1" r="1.2" fill="{eyes}"/>'},
		"smile": {"name": "Smile", "layer": "mouth", "svg": '<path d="M-4 6q4 3 8 0" fill="none" stroke="{ink}" stroke-width="2.2" stroke-linecap="round"/>'},
		"teeth": {"name": "Teeth", "layer": "mouth", "svg": '<path d="M-7 5h14l-2 5h-10z" fill="#fff" stroke="{ink}" stroke-width="1.8" stroke-linejoin="round"/><path d="M-3 5v5M0 5v5M3 5v5" stroke="{ink}" stroke-width="1.3"/>'},
		"fangs": {"name": "Fangs", "layer": "mouth", "svg": '<path d="M-6 5h12" stroke="{ink}" stroke-width="2.2" stroke-linecap="round"/><path d="M-5 5l1.500 5 1.500-5zM2 5l1.500 5 1.500-5z" fill="#fff" stroke="{ink}" stroke-width="1"/>'},
		"beak": {"name": "Beak", "layer": "mouth", "svg": '<path d="M-4 4h8l-4 7z" fill="{second}" stroke="{ink}" stroke-width="1.8" stroke-linejoin="round"/>'},
		"open_mouth": {"name": "Open", "layer": "mouth", "svg": '<ellipse cx="0" cy="8" rx="4" ry="3.500" fill="{ink}"/>'},
		# On top: (0, 0) is the highest point of the head.
		"horns": {"name": "Horns", "layer": "top", "svg": '<path d="M-10 6q-9-6-6-16 3 7 11 11zM10 6q9-6 6-16-3 7-11 11z" fill="#efe3c4" {line}/>'},
		"ears": {"name": "Pointed ears", "layer": "top", "svg": '<path d="M-11 8l-3-15 10 8zM11 8l3-15-10 8z" fill="{main}" {line}/>'},
		"crown": {"name": "Crown", "layer": "top", "svg": '<path d="M-10 3l-2-13 7 6 5-9 5 9 7-6-2 13q-10 3-20 0z" fill="#f2c14b" {line}/><circle cx="0" cy="-2" r="2" fill="#e0564b"/>'},
		"wizard_hat": {"name": "Pointed hat", "layer": "top", "svg": '<path d="M-16 5q16 6 32 0l-7-5-6-20q-5 5-7 20z" fill="{second}" {line}/>'},
		"flame": {"name": "Flame", "layer": "top", "svg": '<path d="M-9 4q-4-8 2-14 1 5 4 6-2-9 5-15 0 8 5 12 4 5 1 11z" fill="#ff8a3c" {line}/><path d="M-3 4q-1-5 3-8 3 4 2 8z" fill="#ffe45c"/>'},
		"leaf": {"name": "Leaf", "layer": "top", "svg": '<path d="M0 3q-1-7 0-9" stroke="{ink}" stroke-width="3"/><path d="M0-5q2-11 14-10 0 10-14 10z" fill="#6fbf5e" {line}/>'},
		"feelers": {"name": "Feelers", "layer": "top", "svg": '<path d="M-4 3q-2-11-10-13M4 3q2-11 10-13" fill="none" stroke="{ink}" stroke-width="2.5" stroke-linecap="round"/><circle cx="-14" cy="-10" r="2.8" fill="{second}" stroke="{ink}" stroke-width="1.5"/><circle cx="14" cy="-10" r="2.8" fill="{second}" stroke="{ink}" stroke-width="1.5"/>'},
		"spike_top": {"name": "Spikes", "layer": "top", "svg": '<path d="M-12 6l-2-10 7 5 2-9 5 7 5-7 2 9 7-5-2 10z" fill="{dark}" {line}/>'},
		# In the hand: (0, 0) is the hand, the thing points up.
		"sword": {"name": "Sword", "layer": "hand", "svg": '<path d="M-3-4l1-24 3-5 3 5 1 24z" fill="{metal}" {line}/><path d="M-7-3h15" stroke="{ink}" stroke-width="5" stroke-linecap="round"/><path d="M1-2v7" stroke="#8a5a34" stroke-width="4" stroke-linecap="round"/>'},
		"axe": {"name": "Axe", "layer": "hand", "svg": '<path d="M0 12v-42" stroke="{ink}" stroke-width="6" stroke-linecap="round"/><path d="M0 12v-42" stroke="#8a5a34" stroke-width="3" stroke-linecap="round"/><path d="M0-31q12-2 11 9 1 10-11 8z" fill="{metal}" {line}/>'},
		"club": {"name": "Club", "layer": "hand", "svg": '<path d="M-2 7l-4-28q0-9 7-9t7 9l-5 28z" fill="#8a5a34" {line}/><circle cx="-1" cy="-20" r="1.5" fill="{ink}"/><circle cx="4" cy="-14" r="1.5" fill="{ink}"/>'},
		"staff": {"name": "Staff", "layer": "hand", "svg": '<path d="M0 20v-46" stroke="{ink}" stroke-width="6" stroke-linecap="round"/><path d="M0 20v-46" stroke="#8a5a34" stroke-width="3" stroke-linecap="round"/><circle cx="0" cy="-30" r="6" fill="{eyes}" {line}/>'},
		"bow": {"name": "Bow", "layer": "hand", "svg": '<path d="M0-22q14 6 14 22t-14 22" fill="none" stroke="{ink}" stroke-width="6" stroke-linecap="round"/><path d="M0-22q14 6 14 22t-14 22" fill="none" stroke="#a36b3c" stroke-width="3" stroke-linecap="round"/><path d="M0-22v44" stroke="#efe9d8" stroke-width="1.500"/>'},
		"spear": {"name": "Spear", "layer": "hand", "svg": '<path d="M0 22v-50" stroke="{ink}" stroke-width="5.500" stroke-linecap="round"/><path d="M0 22v-50" stroke="#8a5a34" stroke-width="2.500" stroke-linecap="round"/><path d="M-5-27l5-14 5 14z" fill="{metal}" {line}/>'},
		"claws": {"name": "Claws", "layer": "hand", "svg": '<circle cx="0" cy="0" r="5" fill="{main}" {line}/><path d="M-3-4l-2-9M1-5v-9M4-3l4-8" stroke="{ink}" stroke-width="3" stroke-linecap="round"/>'},
		"fist": {"name": "Fist", "layer": "hand", "svg": '<circle cx="0" cy="0" r="7.500" fill="{main}" {line}/>'},
		"torch": {"name": "Torch", "layer": "hand", "svg": '<path d="M0 8v-20" stroke="{ink}" stroke-width="7" stroke-linecap="round"/><path d="M0 8v-20" stroke="#8a5a34" stroke-width="4" stroke-linecap="round"/><path d="M-6-13q-2-8 6-15 8 7 6 15-6 4-12 0z" fill="#ff8a3c" {line}/>'},
		"round_shield": {"name": "Round shield", "layer": "other_hand", "svg": '<circle cx="0" cy="0" r="12" fill="{second}" {line}/><circle cx="0" cy="0" r="4" fill="{metal}" stroke="{ink}" stroke-width="1.800"/>'},
		"tall_shield": {"name": "Tall shield", "layer": "other_hand", "svg": '<path d="M-10-14q10-5 20 0v14q-1 12-10 17-9-5-10-17z" fill="{metal}" {line}/><path d="M0-15v30" stroke="{second}" stroke-width="3.500"/>'},
		"book": {"name": "Book", "layer": "other_hand", "svg": '<path d="M-9-8h16v15h-16z" fill="{second}" {line}/><path d="M-6-8v15" stroke="{ink}" stroke-width="1.800"/><path d="M1-3l3 3-3 3-3-3z" fill="{eyes}"/>'},
		"left_fist": {"name": "Fist", "layer": "other_hand", "svg": '<circle cx="0" cy="0" r="7.500" fill="{main}" {line}/>'},
		"left_claws": {"name": "Claws", "layer": "other_hand", "svg": '<circle cx="0" cy="0" r="5" fill="{main}" {line}/><path d="M3-4l2-9M-1-5v-9M-4-3l-4-8" stroke="{ink}" stroke-width="3" stroke-linecap="round"/>'},
	},
	"columns": [
		{"key": "layer", "title": "Belongs to", "type": "choice", "start": "top", "again": true, "options": LAYERS},
		{"key": "svg", "title": "Drawing", "type": "long", "start": '<circle cx="0" cy="0" r="8" fill="{main}" {line}/>', "tip": "SVG around (0, 0). {down} in legs is the way to the floor."},
		{"key": "face_x", "title": "Face: to the right", "type": "number", "start": 0.0, "low": -60, "high": 60, "step": 1, "only": ["layer", ["body", "head"]]},
		{"key": "face_y", "title": "Face: down", "type": "number", "start": -20.0, "low": -100, "high": 20, "step": 1, "only": ["layer", ["body", "head"]]},
		{"key": "top_x", "title": "Top: to the right", "type": "number", "start": 0.0, "low": -60, "high": 60, "step": 1, "only": ["layer", ["body", "head"]]},
		{"key": "top_y", "title": "Top: down", "type": "number", "start": -36.0, "low": -100, "high": 20, "step": 1, "only": ["layer", ["body", "head"]], "tip": "Heads and hats begin here"},
		{"key": "hand_x", "title": "Hand: to the right", "type": "number", "start": 16.0, "low": -60, "high": 60, "step": 1, "only": ["layer", ["body"]]},
		{"key": "hand_y", "title": "Hand: down", "type": "number", "start": -20.0, "low": -100, "high": 20, "step": 1, "only": ["layer", ["body"]]},
		{"key": "bottom_y", "title": "Legs: down", "type": "number", "start": -10.0, "low": -60, "high": 0, "step": 1, "only": ["layer", ["body"]], "tip": "Legs begin here"},
	],
}

const FIGURES := {
	"file": "figures", "title": "Figures: ready-made",
	"about": "What the page Figures and the Enemy Maker begin with. \"Keep this figure...\" on the page Figures adds one.",
	"first": {
		"slime": {"name": "Slime", "parts": {"body": "blob", "eyes": "dots", "mouth": "smile"}, "colors": {"main": Color("#6fbf5e")}, "for": ["fodder", "splitter"]},
		"goblin": {"name": "Goblin", "parts": {"body": "torso", "legs": "two_legs", "head": "round_head", "eyes": "angry", "mouth": "teeth", "top": "ears", "hand": "club"}, "colors": {"main": Color("#7fa84e"), "second": Color("#6b4a32"), "eyes": Color("#ffe45c")}, "for": ["fighter", "fodder"]},
		"skeleton": {"name": "Skeleton", "parts": {"body": "torso", "legs": "thin_legs", "pattern": "ribs", "head": "skull", "eyes": "holes", "hand": "sword"}, "colors": {"main": Color("#5a5568"), "second": Color("#7a6a50"), "eyes": Color("#f7a63b")}, "for": ["fighter"]},
		"bone_archer": {"name": "Bone archer", "parts": {"body": "torso", "legs": "thin_legs", "pattern": "ribs", "head": "skull", "eyes": "holes", "hand": "bow", "back": "cape"}, "colors": {"main": Color("#5a5568"), "second": Color("#6b3f4a"), "eyes": Color("#f7a63b")}, "for": ["shooter"]},
		"ghost": {"name": "Ghost", "parts": {"body": "sheet", "eyes": "holes", "mouth": "open_mouth"}, "colors": {"main": Color("#d6e4ee"), "eyes": Color("#7fd4ff")}, "for": ["ghost"]},
		"necromancer": {"name": "Necromancer", "parts": {"body": "robe", "head": "hood", "eyes": "glowing", "hand": "staff", "other_hand": "book"}, "colors": {"main": Color("#4a3f63"), "second": Color("#38304d"), "eyes": Color("#9be05a")}, "for": ["caller", "healer"]},
		"wolf": {"name": "Wolf", "parts": {"body": "beast", "legs": "four_legs", "head": "wolf_head", "eyes": "glowing", "back": "tail"}, "colors": {"main": Color("#7d8494"), "eyes": Color("#ffe45c")}, "for": ["runner"]},
		"spider": {"name": "Spider", "parts": {"body": "ball", "legs": "spider_legs", "eyes": "many_eyes", "mouth": "fangs", "pattern": "spots"}, "colors": {"main": Color("#5b4a6b"), "eyes": Color("#e0564b")}, "for": ["jumper"]},
		"golem": {"name": "Golem", "parts": {"body": "block", "legs": "two_legs", "pattern": "cracks", "eyes": "glowing", "hand": "fist", "other_hand": "left_fist"}, "colors": {"main": Color("#8d93a3"), "second": Color("#6b7080"), "eyes": Color("#7fd4ff")}, "for": ["brute", "tower"]},
		"knight": {"name": "Knight", "parts": {"body": "torso", "legs": "two_legs", "head": "helmet", "pattern": "plate", "eyes": "glowing", "hand": "spear", "other_hand": "tall_shield"}, "colors": {"main": Color("#5f6c8c"), "second": Color("#b04a4a"), "metal": Color("#a9b3c6"), "eyes": Color("#f7a63b")}, "for": ["shield"]},
		"imp": {"name": "Imp", "parts": {"body": "ball", "legs": "thin_legs", "back": "bat_wings", "eyes": "angry", "mouth": "fangs", "top": "horns"}, "colors": {"main": Color("#c9503f"), "second": Color("#8f3540"), "eyes": Color("#ffe45c")}, "for": ["runner", "shooter"]},
		"bomb_bug": {"name": "Bomb beetle", "parts": {"body": "ball", "legs": "spider_legs", "back": "shell", "eyes": "white", "top": "flame"}, "colors": {"main": Color("#3f3a4a"), "second": Color("#a8483a")}, "for": ["bomber"]},
		"mushroom": {"name": "Pumpkin man", "parts": {"body": "torso", "legs": "roots", "head": "pumpkin", "eyes": "angry", "mouth": "teeth", "hand": "claws", "other_hand": "left_claws"}, "colors": {"main": Color("#5f7a45"), "second": Color("#e58a3a"), "eyes": Color("#ffe45c")}, "for": ["fighter", "bomber"]},
		"shaman": {"name": "Shaman", "parts": {"body": "robe", "head": "round_head", "eyes": "white", "mouth": "teeth", "top": "horns", "hand": "torch"}, "colors": {"main": Color("#a5683e"), "second": Color("#6b8a4e")}, "for": ["healer", "caller"]},
		"plant": {"name": "Biting plant", "parts": {"body": "worm", "legs": "roots", "eyes": "white", "mouth": "teeth", "top": "leaf", "pattern": "spots"}, "colors": {"main": Color("#5fa050")}, "for": ["tower", "splitter"]},
		"demon_king": {"name": "Demon king", "parts": {"body": "egg", "legs": "two_legs", "back": "bat_wings", "eyes": "three_eyes", "mouth": "teeth", "top": "crown", "hand": "axe", "other_hand": "left_claws"}, "colors": {"main": Color("#a33f4a"), "second": Color("#4a2f45"), "eyes": Color("#ffe45c")}, "for": ["boss"]},
	},
	"columns": [
		{"key": "for", "title": "Fits the roles", "type": "several", "list": EnemyLists.ROLES, "start": [], "tip": "The Enemy Maker offers it for these"},
	],
}

const POSES := {
	"file": "figure_poses", "title": "Figures: poses", "fixed": true,
	"about": "How a figure changes while it gets ready and while it hits.",
	"first": {
		"calm": {"name": "Calm"},
		"ready": {"name": "Gets ready", "wide": 108.0, "high": 92.0, "lean": -7.0, "weapon": -50.0, "brows": true},
		"hit": {"name": "Hits", "wide": 96.0, "high": 104.0, "lean": 9.0, "weapon": 62.0, "brows": true},
	},
	"columns": [
		{"key": "wide", "title": "Width", "type": "number", "start": 100.0, "low": 20, "high": 300, "step": 1, "unit": "%"},
		{"key": "high", "title": "Height", "type": "number", "start": 100.0, "low": 20, "high": 300, "step": 1, "unit": "%"},
		{"key": "lean", "title": "Leans forward", "type": "number", "start": 0.0, "low": -90, "high": 90, "step": 1, "unit": "°"},
		{"key": "weapon", "title": "Its hand turns", "type": "number", "start": 0.0, "low": -180, "high": 180, "step": 1, "unit": "°"},
		{"key": "brows", "title": "Looks angry", "type": "flag", "start": false},
	],
}

const START_COLORS := {"main": Color("#7f9a5a"), "second": Color("#6b5a4a"), "eyes": Color("#ffe45c"), "metal": Color("#dfe4ee"), "ink": Color("#2b2130")}


## A figure is {"parts": {layer: key}, "colors": {main: Color, ...}, "wide": 1.0, "high": 1.0, "shadow": true}
static func from_list(key: String) -> Dictionary:
	var record := MadeLists.record(FIGURES, key).duplicate(true)
	return {"parts": record.get("parts", {}), "colors": record.get("colors", {}), "wide": record.get("wide", 1.0), "high": record.get("high", 1.0), "shadow": record.get("shadow", true)}


## Keys of the ready-made figures that fit a role; all of them if none does.
static func for_role(role: String) -> Array:
	var all := MadeLists.records(FIGURES).keys()
	var fits := all.filter(func(key: String) -> bool: return role in MadeLists.value(FIGURES, key, "for"))
	return fits if fits else all


static func parts_of(layer: String) -> Array:
	return MadeLists.records(PARTS).keys().filter(func(key: String) -> bool: return MadeLists.value(PARTS, key, "layer") == layer)


## Any figure: always a body and eyes, the rest now and then.
static func surprise() -> Dictionary:
	var parts := {}
	for layer: String in LAYERS:
		var able := parts_of(layer)
		var often: float = {"body": 1.0, "eyes": 1.0, "legs": 0.75, "head": 0.4, "mouth": 0.7}.get(layer, 0.45)
		if able and randf() < often:
			parts[layer] = able.pick_random()
	var hue := randf()
	return {"parts": parts, "wide": randf_range(0.9, 1.1), "high": randf_range(0.9, 1.15), "shadow": true, "colors": {
		"main": Color.from_hsv(hue, randf_range(0.25, 0.6), randf_range(0.45, 0.8)),
		"second": Color.from_hsv(fposmod(hue + randf_range(0.3, 0.7), 1.0), randf_range(0.3, 0.6), randf_range(0.35, 0.65)),
		"eyes": Color.from_hsv(randf(), 0.6, 1.0)}}


static func svg(figure: Dictionary, pose := "calm", box := Rect2(Vector2.ZERO, PAPER)) -> String:
	var parts: Dictionary = figure["parts"]
	var of := func(layer: String, column: String) -> float: return MadeLists.value(PARTS, parts.get(layer, ""), column)
	var change := func(column: String) -> Variant: return MadeLists.value(POSES, pose, column)
	var has_head: bool = MadeLists.has(PARTS, parts.get("head", ""))
	var top := Vector2(of.call("body", "top_x"), of.call("body", "top_y"))
	var face := Vector2(of.call("body", "face_x"), of.call("body", "face_y"))
	var hat := top
	if has_head:
		# A little lower, so that there is no gap at the neck.
		top.y += 3.0
		face = top + Vector2(of.call("head", "face_x"), of.call("head", "face_y"))
		hat = top + Vector2(of.call("head", "top_x"), of.call("head", "top_y"))
	var bottom: float = of.call("body", "bottom_y")
	var middle := Vector2(0, (of.call("body", "top_y") + bottom) / 2.0)
	var hand := Vector2(of.call("body", "hand_x"), of.call("body", "hand_y"))
	var places := {"body": Vector2.ZERO, "legs": Vector2(0, bottom), "back": middle, "pattern": middle, "head": top, "eyes": face, "mouth": face, "top": hat, "hand": hand, "other_hand": Vector2(-hand.x, hand.y)}
	var drawn := ""
	for layer: String in LAYERS:
		var key: String = parts.get(layer, "")
		if not MadeLists.has(PARTS, key):
			continue
		var turn: float = change.call("weapon") if layer == "hand" else -float(change.call("weapon")) * 0.25 if layer == "other_hand" else 0.0
		drawn += '<g transform="translate(%.1f %.1f) rotate(%.1f)">%s</g>' % [places[layer].x, places[layer].y, turn, str(MadeLists.value(PARTS, key, "svg"))]
		if layer == "eyes" and change.call("brows"):
			drawn += '<g transform="translate(%.1f %.1f)"><path d="M-11-8l9 4M11-8l-9 4" stroke="{ink}" stroke-width="2.6" stroke-linecap="round"/></g>' % [face.x, face.y]
	drawn = drawn.replace("{line}", 'stroke="{ink}" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"').replace("{down}", "%.1f" % maxf(3.0 - bottom, 3.0))
	var colors := START_COLORS.duplicate()
	colors.merge(figure.get("colors", {}), true)
	colors["dark"] = colors["main"].darkened(0.3)
	colors["light"] = colors["main"].lightened(0.35)
	for key: String in colors:
		drawn = drawn.replace("{%s}" % key, "#" + Color(colors[key]).to_html(false))
	var shadow := '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="4" fill="#000" opacity=".25"/>' % [GROUND.x, GROUND.y, 20.0 * figure.get("wide", 1.0)] if figure.get("shadow", true) else ""
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%.1f %.1f %.1f %.1f">%s<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%.3f %.3f)">%s</g></svg>' % [
		roundi(box.size.x * 2.0), roundi(box.size.y * 2.0), box.position.x, box.position.y, box.size.x, box.size.y, shadow,
		GROUND.x, GROUND.y, change.call("lean"), figure.get("wide", 1.0) * float(change.call("wide")) / 100.0, figure.get("high", 1.0) * float(change.call("high")) / 100.0, drawn]


static func image(text: String, scale := 1.0) -> Image:
	var made := Image.new()
	if made.load_svg_from_string(text, scale) != OK:
		return Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	return made


static func texture(figure: Dictionary, pose := "calm", scale := 0.5, box := Rect2(Vector2.ZERO, PAPER)) -> Texture2D:
	return ImageTexture.create_from_image(image(svg(figure, pose, box), scale))


## The part of the paper that all poses need: the figure stands at the same place in all of its pictures.
static func box_of(figure: Dictionary) -> Rect2:
	var used := Rect2i()
	for pose: String in MadeLists.records(POSES):
		var one := image(svg(figure, pose), 0.5).get_used_rect()
		used = used.merge(one) if used.has_area() else one
	if not used.has_area():
		return Rect2(Vector2.ZERO, PAPER)
	return Rect2(used).grow(1.5).intersection(Rect2(Vector2.ZERO, PAPER))


## How much of the picture the calm figure fills, from top to bottom: small figures with a long spear look small otherwise.
static func filled(figure: Dictionary) -> float:
	var box := box_of(figure)
	return clampf(image(svg(figure, "calm", box), 0.5).get_used_rect().size.y / maxf(box.size.y, 1.0), 0.3, 1.0)


## Writes <name>.svg, <name>_ready.svg and <name>_hit.svg; returns pose -> path.
static func write(figure: Dictionary, folder: String, name: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(folder)
	var box := box_of(figure)
	var result := {}
	for pose: String in MadeLists.records(POSES):
		var path := folder.path_join(name + ("" if pose == "calm" else "_" + pose) + ".svg")
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(svg(figure, pose, box))
		file.close()
		result[pose] = path
	return result


## A picture in another color. Only an svg can be drawn anew: its strong colors get the new hue, gray ones and the
## outline stay. "" for other kinds of files; those can only be tinted.
static func recolored(picture: Texture2D, to: Color) -> String:
	if picture == null or not picture.resource_path.ends_with(".svg"):
		return ""
	var text := FileAccess.get_file_as_string(picture.resource_path)
	var finder := RegEx.create_from_string("#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{3})\\b")
	var found := finder.search_all(text)
	found.reverse()
	var count := 0
	for each in found:
		var color := Color(each.get_string())
		if color.s < 0.25 or color.v < 0.3:
			continue
		var made := Color.from_hsv(to.h, clampf(maxf(color.s, to.s) * 1.1, 0.0, 1.0), clampf(color.v * 1.1, 0.0, 1.0))
		text = text.substr(0, each.get_start()) + "#" + made.to_html(false) + text.substr(each.get_end())
		count += 1
	return text if count else ""
