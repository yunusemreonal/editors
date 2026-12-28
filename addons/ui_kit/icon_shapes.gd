@tool
## Shapes of the Icon Maker and turning them into SVG.
## A shape is drawn once in a 64×64 box; {m} is the main color, {l} its light side, {d} its dark side,
## {s} the second color and {sl} / {sd} its light and dark sides.
## Shapes, backgrounds, styles and colors are lists of the Definitions window.
## The settings are written inside the SVG file, so an icon can be opened and changed again later.

const MARK := "<!--icon_maker "

const START := {
	"shape": "ingot", "color": "#aab4be", "second": "#8a6238", "shading": 0.22, "outline": 3.0,
	"outline_color": START_OUTLINE, "size": 1.0, "turn": 0, "flip": false, "level": 0, "mark": "", "mark_color": "#e0564b", "mark_place": "right_down", "mark_size": 0.45, "level_color": "#f2c94c", "back": "none", "back_color": "#3d4a55",
}
## Corners the small second shape can stand in.
const PLACES := {"right_down": ["Bottom right", 46.0, 46.0], "left_down": ["Bottom left", 18.0, 46.0], "right_up": ["Top right", 46.0, 18.0], "left_up": ["Top left", 18.0, 18.0], "middle": ["Middle", 32.0, 32.0]}
const START_OUTLINE := "#2b2118"

const SHAPES := {
	"file": "kit_shapes", "title": "Icon shapes", "least": 1,
	"about": "Shapes of the Icon Maker, drawn in a box of 64 × 64. In the Icon Maker \"Add a shape...\" takes one from any SVG file, for example from a free icon pack.",
	"first": {
		"ingot": {"name": "Ingot", "body": "<path d='M8 46l8-18h32l8 18z' fill='{m}'/><path d='M16 28l5-8h22l5 8z' fill='{l}'/><path d='M8 46l8-18h7l-6 18z' fill='{d}' stroke='none'/><path d='M8 46l8-18h32l8 18z' fill='none'/>"},
		"ingots": {"name": "Ingots", "body": "<path d='M5 50l6-15h16l6 15zM31 50l6-15h16l6 15zM18 33l6-15h16l6 15z' fill='{m}'/><path d='M11 35l3-5h10l3 5zM37 35l3-5h10l3 5zM24 18l3-5h10l3 5z' fill='{l}'/>"},
		"plate": {"name": "Plate", "body": "<path d='M6 38l22-14 30 8-22 16z' fill='{l}'/><path d='M6 38v6l30 10v-6zM36 48v6l22-16v-6z' fill='{d}'/><path d='M20 37l10-6M30 40l10-6' fill='none' stroke='{m}' stroke-width='2.5'/>"},
		"sheets": {"name": "Sheets", "body": "<path d='M8 44l22-12 26 7-22 13z' fill='{d}'/><path d='M8 35l22-12 26 7-22 13z' fill='{m}'/><path d='M8 26l22-12 26 7-22 13z' fill='{l}'/>"},
		"rods": {"name": "Rods", "body": "<path d='M10 44l32-32 6 6-32 32zM18 52l32-32 6 6-32 32z' fill='{m}'/><path d='M13 41l29-29 3 3-29 29zM21 49l29-29 3 3-29 29z' fill='{l}' stroke='none'/><path d='M10 44l32-32 6 6-32 32zM18 52l32-32 6 6-32 32z' fill='none'/><path d='M22 26l16 16' fill='none' stroke='{s}' stroke-width='4'/>"},
		"pipe": {"name": "Pipe", "body": "<path d='M10 24h28c8 0 14 6 14 14v16H38V40c0-1-1-2-2-2H10z' fill='{m}'/><path d='M12 27h26c5 0 10 3 11 9' fill='none' stroke='{l}' stroke-width='4'/><path d='M6 20h8v22H6zM34 50h22v8H34z' fill='{d}'/>"},
		"coil": {"name": "Wire coil", "body": "<ellipse cx='32' cy='46' rx='20' ry='8' fill='{s}'/><path d='M17 18h30v26H17z' fill='{m}'/><path d='M17 24h30M17 31h30M17 38h30' fill='none' stroke='{d}' stroke-width='2.5'/><path d='M17 18v26M47 18v26' fill='none'/><ellipse cx='32' cy='17' rx='20' ry='8' fill='{sl}'/><ellipse cx='32' cy='17' rx='6' ry='2.5' fill='{sd}'/><path d='M47 40c8 0 8 10 13 8' fill='none' stroke='{m}' stroke-width='3'/>"},
		"gear": {"name": "Gear", "body": "<path d='M26.7 12.7L27.4 5.4L36.6 5.4L37.3 12.7L41.9 14.6L47.6 10.0L54.0 16.4L49.4 22.1L51.3 26.7L58.6 27.4L58.6 36.6L51.3 37.3L49.4 41.9L54.0 47.6L47.6 54.0L41.9 49.4L37.3 51.3L36.6 58.6L27.4 58.6L26.7 51.3L22.1 49.4L16.4 54.0L10.0 47.6L14.6 41.9L12.7 37.3L5.4 36.6L5.4 27.4L12.7 26.7L14.6 22.1L10.0 16.4L16.4 10.0L22.1 14.6z' fill='{m}'/><circle cx='32' cy='32' r='14' fill='{l}'/><circle cx='32' cy='32' r='6' fill='{o}'/>"},
		"bolt": {"name": "Bolt", "body": "<path d='M25 26h14v30H25z' fill='{m}'/><path d='M25 34l14-4M25 42l14-4M25 50l14-4' fill='none' stroke='{d}' stroke-width='3'/><path d='M25 26v30h14V26' fill='none'/><path d='M14 14l6-6h24l6 6v8l-5 5H19l-5-5z' fill='{l}'/><path d='M25 9v17M39 9v17' fill='none' stroke='{d}' stroke-width='2.5'/>"},
		"spring": {"name": "Spring", "body": "<path d='M16 12h32M16 52h32M18 13l28 9-28 7 28 8-28 7 28 7' fill='none' stroke='{o}' stroke-width='9'/><path d='M16 12h32M16 52h32M18 13l28 9-28 7 28 8-28 7 28 7' fill='none' stroke='{m}' stroke-width='4'/>"},
		"ore": {"name": "Ore", "body": "<path d='M8 50l5-18 12-6 5-12 14-2 6 14 8 12-3 14z' fill='{s}'/><path d='M8 50l5-18 9 6 4 14z' fill='{sd}' stroke='none'/><path d='M8 50l5-18 12-6 5-12 14-2 6 14 8 12-3 14z' fill='none'/><path d='M30 18l8-2 3 7-7 4zM18 36l8-3 4 7-7 5zM39 34l8 1 2 8-8 2z' fill='{m}' stroke-width='2'/><path d='M32 19l5-1 1 3zM20 37l5-2 1 3zM41 36l5 1 0 2z' fill='{l}' stroke='none'/>"},
		"lumps": {"name": "Lumps", "body": "<path d='M6 52l5-15 12-4 9 8-2 11zM30 52l4-13 10-7 11 6 3 14zM18 32l7-14 14 1 5 12-10 9-11-2z' fill='{m}'/><path d='M25 20l12 1 3 6-8-2zM14 39l8-3 4 4-7 1zM38 41l7-5 7 4-7 2z' fill='{l}' stroke='none'/>"},
		"powder": {"name": "Powder", "body": "<path d='M6 52c4-6 10-10 14-18 4-7 8-14 12-14s8 7 12 14c4 8 10 12 14 18z' fill='{m}'/><path d='M32 20c4 0 8 7 12 14 4 8 10 12 14 18H42c2-8-4-20-10-32z' fill='{d}' stroke='none'/><path d='M6 52c4-6 10-10 14-18 4-7 8-14 12-14s8 7 12 14c4 8 10 12 14 18z' fill='none'/><path d='M22 42l1 0M29 32l1 0M27 47l1 0M18 48l1 0M34 40l1 0' fill='none' stroke='{l}' stroke-width='3.5'/>"},
		"gem": {"name": "Gem", "body": "<path d='M18 12h28l12 14-26 30L6 26z' fill='{m}'/><path d='M18 12l6 14h16l6-14z' fill='{l}' stroke='none'/><path d='M40 26h18L32 56z' fill='{d}' stroke='none'/><path d='M18 12h28l12 14-26 30L6 26z' fill='none'/><path d='M6 26h52M24 26l8 30 8-30M18 12l6 14 8-14 8 14 6-14' fill='none' stroke-width='2'/>"},
		"brick": {"name": "Bricks", "body": "<path d='M6 36h24v16H6zM32 36h26v16H32zM18 18h28v16H18z' fill='{m}'/><path d='M8 38h20v4H8zM34 38h22v4H34zM20 20h24v4H20z' fill='{l}' stroke='none'/>"},
		"log": {"name": "Log", "body": "<path d='M16 16l34 10c6 2 8 8 6 14s-8 9-14 8L10 40z' fill='{m}'/><path d='M26 22l22 6M24 38l18 5M34 32l14 4' fill='none' stroke='{d}' stroke-width='2.5'/><ellipse cx='15' cy='28' rx='9' ry='12.5' fill='{sl}'/><ellipse cx='15' cy='28' rx='4' ry='6' fill='none' stroke='{sd}' stroke-width='2.5'/>"},
		"planks": {"name": "Planks", "body": "<path d='M6 40l36-8 16 6-36 10z' fill='{l}'/><path d='M6 40v7l16 8v-7zM22 48v7l36-10v-7z' fill='{d}'/><path d='M6 24l36-8 16 6-36 10z' fill='{l}'/><path d='M6 24v7l16 8v-7zM22 32v7l36-10v-7z' fill='{m}'/><path d='M18 25l18-4M30 27l12-3' fill='none' stroke='{d}' stroke-width='2'/>"},
		"crate": {"name": "Crate", "body": "<path d='M10 12h44v42H10z' fill='{m}'/><path d='M12 25h40M12 40h40' fill='none' stroke='{d}' stroke-width='2.5'/><path d='M46 18l5 5-31 26-6-5z' fill='{l}' stroke-width='2.5'/><path d='M10 12h44v8H10zM10 46h44v8H10zM10 12h8v42h-8zM46 12h8v42h-8z' fill='{l}' stroke-width='2.5'/>"},
		"barrel": {"name": "Barrel", "body": "<path d='M16 10h32c6 14 6 30 0 44H16c-6-14-6-30 0-44z' fill='{m}'/><path d='M38 11h9c6 13 6 29 0 42h-9c4-13 4-29 0-42z' fill='{d}' stroke='none'/><path d='M16 10h32c6 14 6 30 0 44H16c-6-14-6-30 0-44z' fill='none'/><path d='M13 20h38v6H13zM13 39h38v6H13z' fill='{s}' stroke-width='2.5'/><path d='M21 13v5M20 29v7' fill='none' stroke='{l}' stroke-width='3'/>"},
		"drum": {"name": "Drum", "body": "<path d='M12 14v36c0 5 9 8 20 8s20-3 20-8V14z' fill='{m}'/><path d='M12 28c0 5 9 8 20 8s20-3 20-8M12 41c0 5 9 8 20 8s20-3 20-8' fill='none' stroke='{d}'/><path d='M12 14v36c0 5 9 8 20 8s20-3 20-8V14' fill='none'/><ellipse cx='32' cy='14' rx='20' ry='8' fill='{l}'/><circle cx='40' cy='14' r='2.5' fill='{o}' stroke='none'/><path d='M32 32c5 6 7 8 7 12a7 7 0 0 1-14 0c0-4 2-6 7-12z' fill='{s}' stroke-width='2.5'/>"},
		"bottle": {"name": "Flask", "body": "<path d='M26 10h12v14l14 24c2 5-1 8-5 8H17c-4 0-7-3-5-8l14-24z' fill='#e6eef2'/><path d='M20 36h24l8 13c1 4-1 7-5 7H17c-4 0-6-3-5-7z' fill='{m}' stroke='none'/><circle cx='26' cy='45' r='3' fill='{l}' stroke='none'/><circle cx='36' cy='49' r='2.2' fill='{l}' stroke='none'/><path d='M26 10h12v14l14 24c2 5-1 8-5 8H17c-4 0-7-3-5-8l14-24z' fill='none'/><path d='M23 6h18v6H23z' fill='{s}'/>"},
		"canister": {"name": "Canister", "body": "<path d='M12 18h28l12 10v28H12z' fill='{m}'/><path d='M16 22h4v30h-4z' fill='{l}' stroke='none'/><path d='M18 8h18v10H18z' fill='none'/><path d='M42 8h10v11H42z' fill='{s}'/><path d='M22 30l20 18M42 30L22 48' fill='none' stroke='{d}' stroke-width='4'/>"},
		"can": {"name": "Can", "body": "<path d='M14 14v36c0 4 8 7 18 7s18-3 18-7V14z' fill='{m}'/><path d='M14 24v18c0 4 8 7 18 7s18-3 18-7V24c0 4-8 7-18 7s-18-3-18-7z' fill='{s}' stroke-width='2.5'/><ellipse cx='32' cy='14' rx='18' ry='7' fill='{l}'/><ellipse cx='32' cy='14' rx='11' ry='3.5' fill='none' stroke-width='2'/>"},
		"sack": {"name": "Sack", "body": "<path d='M22 18c-10 8-16 20-14 30 1 7 8 8 24 8s23-1 24-8c2-10-4-22-14-30z' fill='{m}'/><path d='M42 18c10 8 16 20 14 30-1 6-6 8-16 8 6-10 6-26-2-38z' fill='{d}' stroke='none'/><path d='M22 18c-10 8-16 20-14 30 1 7 8 8 24 8s23-1 24-8c2-10-4-22-14-30z' fill='none'/><path d='M22 18l-6-10 9 3 7-4 7 4 9-3-6 10z' fill='{l}'/><path d='M20 19h24' fill='none' stroke='{s}' stroke-width='5'/><circle cx='30' cy='39' r='7' fill='{s}' stroke-width='2.5'/>"},
		"cloth": {"name": "Cloth roll", "body": "<path d='M20 14h32v34H20z' fill='{m}'/><path d='M20 42h32v16l-5-4-5 4-6-4-5 4-6-4-5 4z' fill='{l}'/><path d='M20 24h32M20 33h32' fill='none' stroke='{d}' stroke-width='2.5'/><ellipse cx='18' cy='30' rx='10' ry='17' fill='{l}'/><path d='M18 20c5 2 6 18 0 19-5-1-5-13 0-13' fill='none' stroke='{d}' stroke-width='2.5'/>"},
		"circuit": {"name": "Circuit", "body": "<path d='M8 12h48v40H8z' fill='{m}'/><path d='M14 20h10v8M14 44h8l6-6M50 20h-8M50 44H40M32 12v8M32 52v-8' fill='none' stroke='{s}' stroke-width='3'/><path d='M22 22h20v20H22z' fill='{o}'/><path d='M26 26h12v4H26z' fill='{l}' stroke='none'/><circle cx='14' cy='20' r='2.5' fill='{s}' stroke='none'/><circle cx='50' cy='20' r='2.5' fill='{s}' stroke='none'/><circle cx='14' cy='44' r='2.5' fill='{s}' stroke='none'/><circle cx='50' cy='44' r='2.5' fill='{s}' stroke='none'/>"},
		"motor": {"name": "Motor", "body": "<path d='M4 30h12v8H4z' fill='{s}'/><path d='M16 16h34v36H16z' fill='{m}'/><path d='M23 17v34M30 17v34M37 17v34' fill='none' stroke='{d}' stroke-width='3'/><path d='M50 20h8v28h-8zM22 8h20v8H22zM18 52h30v5H18z' fill='{l}'/>"},
		"battery": {"name": "Battery", "body": "<path d='M14 16h36v40H14z' fill='{m}'/><path d='M14 16h36v12H14z' fill='{s}'/><path d='M24 8h16v8H24z' fill='{l}'/><path d='M35 31l-9 12h6l-3 10 10-13h-6z' fill='{l}' stroke-width='2'/>"},
		"bulb": {"name": "Bulb", "body": "<path d='M32 6c11 0 19 8 19 18 0 8-5 11-8 18H21c-3-7-8-10-8-18C13 14 21 6 32 6z' fill='{m}'/><path d='M20 24c0-7 5-11 11-11' fill='none' stroke='{l}' stroke-width='4'/><path d='M22 42h20v6H22zM24 48h16v6H24z' fill='{s}'/>"},
		"shell": {"name": "Shell", "body": "<path d='M22 28C22 16 27 8 32 6c5 2 10 10 10 22z' fill='{s}'/><path d='M22 28h20v24H22z' fill='{m}'/><path d='M26 30h4v20h-4z' fill='{l}' stroke='none'/><path d='M19 52h26v6H19z' fill='{d}'/>"},
		"tool": {"name": "Wrench", "body": "<path d='M44 8c-8-3-16 3-15 12L10 40c-7 6 2 16 9 10l20-19c9 1 15-7 12-15l-8 7-7-2-1-7z' fill='{m}'/><circle cx='16' cy='45' r='2.5' fill='{o}' stroke='none'/><path d='M20 38l14-14' fill='none' stroke='{l}' stroke-width='4'/>"},
		"tire": {"name": "Tire", "body": "<circle cx='32' cy='32' r='25' fill='{m}'/><circle cx='32' cy='32' r='14' fill='{s}'/><circle cx='32' cy='32' r='4' fill='{o}'/><path d='M12 25c3-8 9-12 16-13' fill='none' stroke='{l}' stroke-width='4'/>"},
		"food": {"name": "Bread", "body": "<path d='M8 34c-4-8 4-16 14-16h20c10 0 18 8 14 16l-3 2v14c0 3-2 4-4 4H15c-2 0-4-1-4-4V36z' fill='{m}'/><path d='M20 24l6 8M30 24l6 8M40 24l6 8' fill='none' stroke='{l}' stroke-width='4'/>"},
		"box": {"name": "Package", "body": "<path d='M8 22l24-10 24 10v24L32 58 8 46z' fill='{m}'/><path d='M8 22l24 11 24-11-24-10z' fill='{l}' stroke='none'/><path d='M32 33l24-11v24L32 58z' fill='{d}' stroke='none'/><path d='M8 22l24-10 24 10v24L32 58 8 46zM8 22l24 11 24-11M32 33v25' fill='none'/><path d='M20 17l24 11v8' fill='none' stroke='{s}' stroke-width='4'/>"},
		"book": {"name": "Blueprint", "body": "<path d='M10 12h38v40H10z' fill='{m}'/><path d='M16 20h14v10H16zM36 20h6v24M16 38h14M16 44h10' fill='none' stroke='{l}' stroke-width='2.5'/><path d='M48 12c8 0 8 9 0 9M48 12v40c-7 0-7 6 0 6 9 0 7-10 7-38' fill='{l}'/>"},
		"machine": {"name": "Machine", "body": "<path d='M8 26h30v30H8z' fill='{m}'/><path d='M38 36h18v20H38z' fill='{d}'/><path d='M14 8h8v18h-8z' fill='{s}'/><circle cx='23' cy='41' r='9' fill='{l}'/><circle cx='23' cy='41' r='3.5' fill='{o}'/><path d='M43 42h8v6h-8z' fill='{s}' stroke-width='2'/><path d='M28 12c4-6 8 0 12-4' fill='none' stroke='{l}'/>"},
		"helmet": {"name": "Helmet", "group": "Items", "body": "<path d='M10 38C10 20 19 9 32 9s22 11 22 29v14H42V40H22v12H10z' fill='{m}'/><path d='M16 36c0-12 5-20 13-22' fill='none' stroke='{l}' stroke-width='4'/><path d='M8 36h48v7H8z' fill='{s}'/><path d='M29 36h6v18h-6z' fill='{s}'/>"},
		"cap": {"name": "Cap", "group": "Items", "body": "<path d='M11 42c0-20 9-32 21-32s21 12 21 32z' fill='{m}'/><path d='M32 10v32M32 10c-7 7-10 18-10 32M32 10c7 7 10 18 10 32' fill='none' stroke='{d}' stroke-width='2.5'/><path d='M7 41h50v10H7z' fill='{s}'/><circle cx='32' cy='10' r='4' fill='{s}'/>"},
		"hood": {"name": "Hood", "group": "Items", "body": "<path d='M32 6c14 4 22 18 22 34l-4 16H14l-4-16C10 24 18 10 32 6z' fill='{m}'/><path d='M32 20c8 0 13 7 13 17 0 9-6 15-13 15s-13-6-13-15c0-10 5-17 13-17z' fill='{o}'/><path d='M14 56h36v-7H14z' fill='{s}'/><path d='M18 26c2-6 6-10 11-12' fill='none' stroke='{l}' stroke-width='3.5'/>"},
		"crown": {"name": "Crown", "group": "Items", "body": "<path d='M8 18l11 12 13-18 13 18 11-12-5 34H13z' fill='{m}'/><path d='M13 44h38v9H13z' fill='{l}'/><circle cx='32' cy='36' r='4' fill='{s}'/><circle cx='20' cy='39' r='2.6' fill='{s}' stroke-width='2'/><circle cx='44' cy='39' r='2.6' fill='{s}' stroke-width='2'/>"},
		"chestplate": {"name": "Armor", "group": "Items", "body": "<path d='M12 12l12-4c2 6 14 6 16 0l12 4 6 14-9 5v23c-10 5-24 5-34 0V31l-9-5z' fill='{m}'/><path d='M32 15v41M18 33c8 4 20 4 28 0' fill='none' stroke='{d}' stroke-width='3'/><path d='M19 20c2 6 6 9 11 9' fill='none' stroke='{l}' stroke-width='3.5'/><path d='M15 45h34v7H15z' fill='{s}'/>"},
		"vest": {"name": "Vest", "group": "Items", "body": "<path d='M14 10l11-3 7 12 7-12 11 3 4 14-7 4v28H17V28l-7-4z' fill='{m}'/><path d='M32 19v37' fill='none' stroke='{o}' stroke-width='3'/><path d='M27 28h10M27 36h10M27 44h10' fill='none' stroke='{s}' stroke-width='3'/><path d='M17 48h30v8H17z' fill='{s}'/><path d='M20 16l3 14' fill='none' stroke='{l}' stroke-width='3.5'/>"},
		"robe": {"name": "Robe", "group": "Items", "body": "<path d='M22 8h20l14 18-8 6-3-4 7 28H12l7-28-3 4-8-6z' fill='{m}'/><path d='M27 8l5 12 5-12z' fill='{l}'/><path d='M32 20v36' fill='none' stroke='{d}' stroke-width='3'/><path d='M19 33h26v6H18z' fill='{s}'/><path d='M12 56h40l-1.500-6h-37z' fill='{s}'/>"},
		"cape": {"name": "Cape", "group": "Items", "body": "<path d='M20 10h24l10 44-7-4-7 6-8-5-8 5-7-6-7 4z' fill='{m}'/><path d='M27 14l-5 34M37 14l5 34' fill='none' stroke='{d}' stroke-width='3'/><path d='M18 7h28v8H18z' fill='{l}'/><circle cx='32' cy='12' r='5' fill='{s}'/>"},
		"gloves": {"name": "Gloves", "group": "Items", "body": "<path d='M16 56V38L8 30c-3-4 2-8 6-5l5 5V13c0-5 6-5 6 0v12-15c0-5 7-5 7 0v15-12c0-5 6-5 6 0v14-8c0-5 6-5 6 0v20c0 5-3 9-6 12v7z' fill='{m}'/><path d='M14 48h26v9H14z' fill='{s}'/><path d='M25 26v8M32 26v8M38 27v7' fill='none' stroke='{d}' stroke-width='2.5'/>"},
		"boots": {"name": "Boots", "group": "Items", "body": "<path d='M22 8h19v28l14 8c3 2 3 9 1 11H20z' fill='{m}'/><path d='M18 8h26v9H18z' fill='{l}'/><path d='M20 50h37v6H20z' fill='{s}'/><path d='M34 26h7M34 33h7' fill='none' stroke='{s}' stroke-width='3'/>"},
		"belt": {"name": "Belt", "group": "Items", "body": "<path d='M4 24c18 8 38 8 56 0v16c-18 8-38 8-56 0z' fill='{m}'/><path d='M8 30c5 2 9 3 13 3.500M43 33.500c5-.5 9-1.500 13-3.500' fill='none' stroke='{l}' stroke-width='2.5'/><path d='M22 22h20v24H22z' fill='{s}'/><path d='M28 28h8v12h-8z' fill='{m}'/><path d='M32 34h10' fill='none' stroke='{o}' stroke-width='3'/>"},
		"ring": {"name": "Ring", "group": "Items", "body": "<path d='M32 22c11 0 19 7 19 17s-8 18-19 18-19-8-19-18 8-17 19-17zM32 30c-7 0-11 4-11 9s4 10 11 10 11-5 11-10-4-9-11-9z' fill='{m}' fill-rule='evenodd'/><path d='M17 40c0-5 3-9 7-11' fill='none' stroke='{l}' stroke-width='3'/><path d='M23 6h18l6 8-15 14L17 14z' fill='{s}'/><path d='M17 14h30M28 14l4 12 4-12' fill='none' stroke='{sl}' stroke-width='2'/>"},
		"amulet": {"name": "Amulet", "group": "Items", "body": "<path d='M14 6c0 18 6 27 18 30 12-3 18-12 18-30' fill='none' stroke='{o}' stroke-width='7'/><path d='M14 6c0 18 6 27 18 30 12-3 18-12 18-30' fill='none' stroke='{m}' stroke-width='3'/><path d='M32 30l14 12-14 17-14-17z' fill='{m}'/><path d='M32 36l7.500 6.500L32 52l-7.500-9.500z' fill='{s}'/>"},
		"round_shield": {"name": "Shield", "group": "Items", "body": "<path d='M8 10c9 2 17 0 24-5 7 5 15 7 24 5 2 24-6 40-24 49C14 50 6 34 8 10z' fill='{m}'/><path d='M32 5v54C50 50 58 34 56 10c-9 2-17 0-24-5z' fill='{d}' stroke='none'/><path d='M8 10c9 2 17 0 24-5 7 5 15 7 24 5 2 24-6 40-24 49C14 50 6 34 8 10z' fill='none'/><path d='M27 18h10v9h8v9h-8v13H27V36h-8v-9h8z' fill='{s}'/>"},
		"vial": {"name": "Potion", "group": "Items", "body": "<path d='M24 8h16v13c9 4 14 10 14 19 0 11-9 18-22 18s-22-7-22-18c0-9 5-15 14-19z' fill='#e6eef2'/><path d='M12.500 36h39c4 13-6 20-19.500 20S8.500 49 12.500 36z' fill='{m}' stroke='none'/><path d='M12.500 36c7 4 13-3 20 0s13 3 19 0' fill='none' stroke='{l}' stroke-width='3'/><circle cx='26' cy='46' r='3' fill='{l}' stroke='none'/><circle cx='37' cy='49' r='2' fill='{l}' stroke='none'/><path d='M24 8h16v13c9 4 14 10 14 19 0 11-9 18-22 18s-22-7-22-18c0-9 5-15 14-19z' fill='none'/><path d='M21 4h22v7H21z' fill='{s}'/>"},
		"bomb": {"name": "Bomb", "group": "Items", "body": "<circle cx='29' cy='38' r='20' fill='{m}'/><path d='M17 33c2-6 6-9 11-10' fill='none' stroke='{l}' stroke-width='4'/><path d='M35 13l12 7-5 9-12-7z' fill='{d}'/><path d='M42 16c2-7 7-9 12-7' fill='none' stroke='{s}' stroke-width='3.5'/><path d='M55 3l2 4 4 1-3 3 1 4-4-2-4 2 1-4-3-3 4-1z' fill='#ffd24a' stroke-width='1.500'/>"},
		"scroll": {"name": "Scroll", "group": "Items", "body": "<path d='M14 14h36v36H14z' fill='{m}'/><path d='M20 24h24M20 31h24M20 38h15' fill='none' stroke='{d}' stroke-width='3'/><path d='M8 8h48v9H8zM8 47h48v9H8z' fill='{l}'/><path d='M4 7h6v11H4zM54 7h6v11h-6zM4 46h6v11H4zM54 46h6v11h-6z' fill='{s}'/>"},
		"spell_book": {"name": "Spell book", "group": "Items", "body": "<path d='M12 8h36c3 0 5 2 5 5v43H17c-4 0-6-3-6-6V9z' fill='{m}'/><path d='M53 48H17c-6 0-6 8 0 8h36z' fill='{l}'/><path d='M18 8v40' fill='none' stroke='{d}' stroke-width='4'/><path d='M35 16l4 8 8 4-8 4-4 8-4-8-8-4 8-4z' fill='{s}'/>"},
		"key": {"name": "Key", "group": "Items", "body": "<path d='M20 8c8 0 14 6 14 13 0 2 0 4-1 6l25 24v7h-9l-4-5h-5v-6h-6v-5l-7-7c-2 1-4 1-7 1C12 36 6 30 6 22S12 8 20 8z' fill='{m}'/><circle cx='17' cy='19' r='5' fill='{o}'/><path d='M31 30l22 22' fill='none' stroke='{l}' stroke-width='3'/>"},
		"coins": {"name": "Coins", "group": "Items", "body": "<path d='M8 40v10c0 4 6 7 14 7s14-3 14-7V40z' fill='{d}'/><ellipse cx='22' cy='40' rx='14' ry='6.500' fill='{m}'/><path d='M28 18v18c0 4 6 7 14 7s14-3 14-7V18z' fill='{d}'/><path d='M28 24c0 4 6 7 14 7s14-3 14-7M28 31c0 4 6 7 14 7s14-3 14-7M8 46c0 4 6 7 14 7s14-3 14-7' fill='none' stroke-width='2.5'/><ellipse cx='42' cy='17' rx='14' ry='6.500' fill='{m}'/><ellipse cx='42' cy='17' rx='7' ry='3' fill='{l}' stroke='none'/>"},
		"apple": {"name": "Apple", "group": "Items", "body": "<path d='M32 20c-6-6-22-4-22 13 0 14 10 26 17 25 3 0 3-1.500 5-1.500s2 1.500 5 1.500c7 1 17-11 17-25 0-17-16-19-22-13z' fill='{m}'/><path d='M17 32c0-6 3-9 7-9' fill='none' stroke='{l}' stroke-width='4'/><path d='M32 20c0-6 1-10 4-14' fill='none' stroke='{o}' stroke-width='4'/><path d='M36 13c4-7 11-8 16-6-1 7-8 10-16 6z' fill='{s}'/>"},
		"meat": {"name": "Meat", "group": "Items", "body": "<path d='M40 40l10 9c1-3 8-2 7 3 0 2-2 3-4 3 0 5-6 5-7 1L36 45z' fill='#f1ead9'/><path d='M12 14c10-10 27-6 32 7 4 10 1 19-5 23-7 4-15 1-22-5C6 31 4 22 12 14z' fill='{m}'/><path d='M15 18c5-5 13-6 18-2' fill='none' stroke='{l}' stroke-width='4'/><path d='M22 27c5-3 11 1 11 6' fill='none' stroke='{d}' stroke-width='3'/>"},
		"heart": {"name": "Heart", "group": "Items", "body": "<path d='M32 56C16 45 7 35 7 23 7 9 25 6 32 18 39 6 57 9 57 23c0 12-9 22-25 33z' fill='{m}'/><path d='M15 23c0-5 3-8 7-8' fill='none' stroke='{l}' stroke-width='5'/>"},
	},
	"columns": [
		{"key": "body", "title": "Drawing (SVG)", "type": "long", "start": "<circle cx='32' cy='32' r='22' fill='{m}'/>", "tip": "Colors: {m} main color, {l} its light side, {d} its dark side, {s} second color, {sl} and {sd} its sides, {o} outline"},
		{"key": "group", "title": "Group", "type": "text", "start": "", "tip": "Shapes with the same word stand together in the Icon Maker"},
	],
}

const BACKS := {
	"file": "kit_icon_backs", "title": "Icon backgrounds",
	"about": "What can stand behind an icon.",
	"first": {
		"circle": {"name": "Circle", "body": "<circle cx='32' cy='32' r='30' fill='{c}'/>", "room": 66},
		"square": {"name": "Square", "body": "<path d='M8 3h48c3 0 5 2 5 5v48c0 3-2 5-5 5H8c-3 0-5-2-5-5V8c0-3 2-5 5-5z' fill='{c}'/>", "room": 74},
		"shield": {"name": "Shield", "body": "<path d='M4 5h56v28c0 14-12 22-28 28C16 55 4 47 4 33z' fill='{c}'/>", "room": 62, "middle": 29},
	},
	"columns": [
		{"key": "body", "title": "Drawing (SVG)", "type": "long", "start": "<circle cx='32' cy='32' r='30' fill='{c}'/>", "tip": "{c}: the background color, {cd}: its dark side, {cl}: its light side"},
		{"key": "room", "title": "Size of the shape in it", "type": "number", "start": 66, "low": 10, "high": 120, "step": 1, "unit": "%"},
		{"key": "middle", "title": "Height of the middle", "type": "number", "start": 32, "low": 0, "high": 64, "step": 1},
	],
}

## Ways an icon can be drawn; chosen at the top of the middle side of the Icon Maker.
const STYLES := {
	"file": "kit_icon_styles", "title": "Icon styles", "least": 1,
	"about": "Shading, outline and background in one click, so that all icons of a game look alike. New icons start with the first one. \"Keep this style\" in the Icon Maker adds one.",
	"first": {
		"normal": {"name": "Normal"},
		"flat": {"name": "Flat", "shading": 0.0, "outline": 0.0},
		"thick": {"name": "Thick outline", "shading": 0.16, "outline": 5.0},
		"soft": {"name": "Soft", "shading": 0.34, "outline": 1.5, "outline_color": Color("#4a3b52")},
		"badge": {"name": "Badge", "shading": 0.2, "outline": 2.5, "back": "circle", "back_color": Color("#3d4a55")},
	},
	"columns": [
		{"key": "shading", "title": "Shading", "type": "number", "start": 0.22, "low": 0, "high": 0.5, "step": 0.02},
		{"key": "outline", "title": "Outline", "type": "number", "start": 3.0, "low": 0, "high": 10, "step": 0.5},
		{"key": "outline_color", "title": "Outline color", "type": "color", "start": Color("#2b2118")},
		{"key": "size", "title": "Size", "type": "number", "start": 1.0, "low": 0.5, "high": 1.2, "step": 0.05},
		{"key": "back", "title": "Background", "type": "one", "start": "none", "records": "kit_icon_backs", "none": "None", "again": true},
		{"key": "back_color", "title": "Its color", "type": "color", "start": Color("#3d4a55")},
	],
}

## Named colors of the right side of the Icon Maker.
const COLORS := {
	"file": "kit_icon_colors", "title": "Icon colors",
	"about": "Materials and colors a whole set of icons can be made in: iron, copper, gold...",
	"first": {
		"iron": {"name": "Iron", "color": Color("#aab4be"), "ticked": true}, "steel": {"name": "Steel", "color": Color("#7d93a8"), "ticked": true},
		"copper": {"name": "Copper", "color": Color("#c8743c"), "ticked": true}, "bronze": {"name": "Bronze", "color": Color("#a8773a")},
		"gold": {"name": "Gold", "color": Color("#e0b43c"), "ticked": true}, "tin": {"name": "Tin", "color": Color("#c9d0cf")},
		"lead": {"name": "Lead", "color": Color("#6a6f7d")}, "coal": {"name": "Coal", "color": Color("#3a3a40")},
		"wood": {"name": "Wood", "color": Color("#a8764a")}, "stone": {"name": "Stone", "color": Color("#8d8a84")},
		"clay": {"name": "Clay", "color": Color("#b5583f")}, "rubber": {"name": "Rubber", "color": Color("#3f4046")},
		"oil": {"name": "Oil", "color": Color("#2f2b3a")}, "sulfur": {"name": "Sulfur", "color": Color("#e3d34a")},
		"glass": {"name": "Glass", "color": Color("#a9d8e0")}, "plastic": {"name": "Plastic", "color": Color("#d9574f")},
	},
	"columns": [
		{"key": "color", "title": "Color", "type": "color", "start": Color("#aab4be")},
		{"key": "second", "title": "Second color", "type": "color", "start": Color(0, 0, 0, 0), "tip": "Transparent: the one chosen in the Icon Maker"},
		{"key": "ticked", "title": "Ticked at first", "type": "flag", "start": false},
	],
}


static func has(shape: String) -> bool:
	return MadeLists.has(SHAPES, shape)


static func keys() -> Array:
	return MadeLists.records(SHAPES).keys()


static func title(shape: String) -> String:
	return MadeLists.title(SHAPES, shape)


## Settings of a new icon: those of the first style.
static func start() -> Dictionary:
	return START.merged(style(MadeLists.records(STYLES).keys()[0]), true)


static func style(key: String) -> Dictionary:
	var result := {}
	for column: Dictionary in STYLES["columns"]:
		var now: Variant = MadeLists.value(STYLES, key, column["key"])
		result[column["key"]] = _hex(now) if now is Color else ("none" if column["key"] == "back" and not now else now)
	return result


## The picture as SVG text. The settings are kept inside.
static func svg(settings: Dictionary) -> String:
	var all := START.merged(settings, true)
	var amount: float = all["shading"]
	var main := Color(str(all["color"]))
	var second := Color(str(all["second"]))
	var colors := {
		"m": "#" + main.to_html(false), "l": _hex(main.lerp(Color.WHITE, amount * 1.3)), "d": _hex(main.lerp(Color("#1a1420"), amount * 1.3)),
		"s": "#" + second.to_html(false), "sl": _hex(second.lerp(Color.WHITE, amount * 1.3)), "sd": _hex(second.lerp(Color("#1a1420"), amount * 1.3)),
		"o": str(all["outline_color"]),
	}
	var body: String = body_of(all).format(colors)
	var back := ""
	var room := 1.0
	var back_color := str(all["back_color"])
	var middle := 32.0
	if all["back"] != "none" and MadeLists.has(BACKS, all["back"]):
		back = str(MadeLists.value(BACKS, all["back"], "body")).format({"c": back_color, "cl": _hex(Color(back_color).lightened(0.25)), "cd": _hex(Color(back_color).darkened(0.25))})
		room = MadeLists.value(BACKS, all["back"], "room") / 100.0
		middle = MadeLists.value(BACKS, all["back"], "middle")
	var wide: float = float(all["size"]) * room
	var mirror := -1.0 if all["flip"] else 1.0
	var place := "translate(32 %s) rotate(%d) scale(%s %s) translate(-32 -32)" % [_n(middle), int(all["turn"]), _n(wide * mirror), _n(wide)]
	var line := "stroke='%s' stroke-width='%s' stroke-linejoin='round' stroke-linecap='round'" % [all["outline_color"], _n(all["outline"])]
	var level := ""
	for i in int(all["level"]):
		level += "<path d='M%d 50l4 4-4 4-4-4z' fill='%s' stroke-width='2'/>" % [56 - i * 10, all["level_color"]]
	if all["mark"] and has(all["mark"]):
		var other := Color(str(all["mark_color"]))
		var painted := colors.merged({"m": _hex(other), "l": _hex(other.lerp(Color.WHITE, amount * 1.3)), "d": _hex(other.lerp(Color("#1a1420"), amount * 1.3))}, true)
		var at: Array = PLACES.get(all["mark_place"], PLACES["right_down"])
		level += "<g transform='translate(%s %s) scale(%s) translate(-32 -32)'>%s</g>" % [_n(at[1]), _n(at[2]), _n(float(all["mark_size"])), body_of({"shape": all["mark"]}).format(painted)]
	return "<svg xmlns='http://www.w3.org/2000/svg' width='128' height='128' viewBox='0 0 64 64'>%s%s--><g %s>%s<g transform='%s'>%s</g>%s</g></svg>\n" % [
		MARK, JSON.stringify(_kept(all)), line, back, place, body, level]


## An icon of an own shape keeps the drawing in its file, so it can be opened again even if the shape was deleted from the list.
static func body_of(settings: Dictionary) -> String:
	var shape := str(settings["shape"])
	if has(shape):
		return str(MadeLists.value(SHAPES, shape, "body"))
	if settings.get("body", ""):
		return str(settings["body"])
	return SHAPES["first"][shape if SHAPES["first"].has(shape) else "ingot"]["body"]


## Settings as they are written in the file. New ones that say nothing special are left out, so that older icons stay as they are.
static func _kept(all: Dictionary) -> Dictionary:
	var result := all.duplicate()
	if not all["mark"]:
		for key: String in ["mark", "mark_color", "mark_place", "mark_size"]:
			result.erase(key)
	for key: String in ["outline_color", "level_color"]:
		if str(result[key]) == str(START[key]):
			result.erase(key)
	if not SHAPES["first"].has(all["shape"]):
		result["body"] = body_of(all)
	else:
		result.erase("body")
	return result


## Takes the drawing out of any SVG file and gives it the colors of the Icon Maker: the color most used becomes the main
## color, others of the same kind its light and dark sides, the next kind the second color.
static func body_from(text: String) -> String:
	var from := text.find("<svg")
	var open := text.find(">", from)
	var to := text.rfind("</svg>")
	if from < 0 or open < 0 or to < open:
		return ""
	var head := text.substr(from, open - from)
	var body := text.substr(open + 1, to - open - 1)
	for pattern: String in ["(?s)<!--.*?-->", "(?s)<(title|desc|metadata|style|script)[^>]*>.*?</\\1>", "(?s)<sodipodi:.*?/>", "\\s(id|class|xml:space|inkscape:[\\w-]+|sodipodi:[\\w-]+)=(\"[^\"]*\"|'[^']*')", "\\s+"]:
		var search := RegEx.create_from_string(pattern)
		body = search.sub(body, " " if pattern == "\\s+" else "", true)
	body = body.strip_edges().replace("\"", "'").replace("{", "").replace("}", "")
	if body.is_empty():
		return ""
	# Single colors, most used first.
	var count := {}
	for found in RegEx.create_from_string("#[0-9a-fA-F]{3,8}\\b").search_all(body):
		var code := found.get_string()
		count[code] = count.get(code, 0) + 1
	var codes: Array = count.keys()
	codes.sort_custom(func(one: String, other: String) -> bool: return count[one] > count[other])
	var main := ""
	var second := ""
	for code: String in codes:
		var color := Color(code)
		var put := "{o}"
		if color.v > 0.22:
			if main.is_empty():
				main = code
				put = "{m}"
			elif _alike(color, Color(main)):
				put = "{l}" if color.get_luminance() > Color(main).get_luminance() else "{d}"
			elif second.is_empty() or _alike(color, Color(second)):
				if second.is_empty():
					second = code
					put = "{s}"
				else:
					put = "{sl}" if color.get_luminance() > Color(second).get_luminance() else "{sd}"
			else:
				continue
		body = RegEx.create_from_string(code + "\\b").sub(body, put, true)
	# A drawing without colors is painted in the main one.
	var paint := "" if main else " fill='{m}'"
	if main.is_empty():
		body = body.replace("fill='currentColor'", "").replace("fill='black'", "").replace("fill='{o}'", "")
	var box := _numbers_of(head, "viewBox")
	if box.size() != 4:
		var side := _numbers_of(head, "width") + _numbers_of(head, "height")
		box = [0.0, 0.0, side[0] if side else 64.0, side[1] if side.size() > 1 else (side[0] if side else 64.0)]
	var factor := 56.0 / maxf(maxf(box[2], box[3]), 0.01)
	return "<g transform='translate(32 32) scale(%s) translate(%s %s)'%s stroke-width='%s'>%s</g>" % [_n(factor), _n(-box[0] - box[2] * 0.5), _n(-box[1] - box[3] * 0.5), paint, _n(3.0 / factor), body]


static func _alike(one: Color, other: Color) -> bool:
	if one.s < 0.12 or other.s < 0.12:
		return one.s < 0.12 and other.s < 0.12
	return absf(wrapf(one.h - other.h, -0.5, 0.5)) < 0.07


static func _numbers_of(head: String, name: String) -> Array:
	var found := RegEx.create_from_string("\\b" + name + "\\s*=\\s*[\"']([^\"']*)[\"']").search(head)
	if found == null:
		return []
	return Array(found.get_string(1).replace(",", " ").split(" ", false)).map(func(each: String) -> float: return each.to_float())


static func _hex(color: Color) -> String:
	return "#" + color.to_html(false)


static func _n(number: float) -> String:
	return String.num(number, 3)


## Settings of an icon made here; empty for any other file.
static func read(file: String) -> Dictionary:
	if file.get_extension() != "svg" or not FileAccess.file_exists(file):
		return {}
	var text := FileAccess.get_file_as_string(file)
	var from := text.find(MARK)
	if from < 0:
		return {}
	from += MARK.length()
	var data: Variant = JSON.parse_string(text.substr(from, text.find("-->", from) - from))
	return START.merged(data, true) if data is Dictionary else {}


## The picture for the screen. pixels: width and height.
static func picture(settings: Dictionary, pixels := 128) -> ImageTexture:
	var image := Image.new()
	if image.load_svg_from_string(svg(settings), pixels / 128.0) != OK:
		return null
	return ImageTexture.create_from_image(image)


## A pixel drawing painted in another color: dark lines stay, the rest takes shades of the color.
static func tinted(drawing: Image, color: Color) -> Image:
	var image := drawing.duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	var low := 1.0
	var high := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.1 and pixel.get_luminance() > 0.2:
				low = minf(low, pixel.get_luminance())
				high = maxf(high, pixel.get_luminance())
	var dark := color.lerp(Color("#1a1420"), 0.4)
	var light := color.lerp(Color.WHITE, 0.4)
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a <= 0.1 or pixel.get_luminance() <= 0.2:
				continue
			var at := inverse_lerp(low, high, pixel.get_luminance()) if high - low > 0.02 else 0.5
			var paint := dark.lerp(color, at * 2.0) if at < 0.5 else color.lerp(light, at * 2.0 - 1.0)
			paint.a = pixel.a
			image.set_pixel(x, y, paint)
	return image
