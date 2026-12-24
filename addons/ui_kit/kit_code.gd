@tool
## Writing code for the selected button: adds the function to the scene's script and connects the signal.
## A one-click version of Godot's Node > Signals > Connect.
extends RefCounted


## The node's most used signal: [signal, value the function receives, when it runs]. Empty if none.
static func signal_of(node: Node) -> Array:
	# Parts with a built-in script: their own signals.
	for own: Array in [["bought", "", "is bought"], ["day_passed", "day: int, month: int, year: int", "passes a day"], ["emptied", "", "reaches zero"], ["tab_changed", "index: int", "changes tab"], ["changed", "value", "changes"]]:
		if node.get_script() and node.has_signal(own[0]):
			return own
	if node is OptionButton:
		return ["item_selected", "index: int", "changes selection"]
	if node is CheckBox or node is CheckButton:
		return ["toggled", "is_on: bool", "is checked or unchecked"]
	if node is BaseButton:
		return ["pressed", "", "is pressed"]
	if node is Slider or node is SpinBox:
		return ["value_changed", "value: float", "changes value"]
	if node is LineEdit:
		return ["text_submitted", "text: String", "receives Enter"]
	if node is TabContainer:
		return ["tab_changed", "tab: int", "changes tab"]
	return []


static func method_of(node: Node, signal_name: String) -> String:
	var plain := ""
	for letter in str(node.name).to_snake_case():
		letter = {"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "i̇": "i"}.get(letter, letter)
		plain += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") else "_"
	while "__" in plain:
		plain = plain.replace("__", "_")
	return "_on_%s_%s" % [plain.strip_edges().trim_prefix("_").trim_suffix("_"), signal_name]


## Where the scene's script is written. If there is none, next to the scene with the same name.
static func script_path(root: Node) -> String:
	var script := root.get_script() as Script
	if script:
		return script.resource_path
	return root.scene_file_path.get_basename() + ".gd"


## Writes and connects the code. Returns {"script": Script, "line": int} or {"error": "..."}.
static func write(root: Node, node: Node) -> Dictionary:
	var info := signal_of(node)
	if info.is_empty():
		return {"error": "This part has no event to catch in code. Select a button, slider, checkbox or text field."}
	if root.scene_file_path.is_empty():
		return {"error": "Save the scene first (Ctrl+S), then press again."}
	var script := root.get_script() as GDScript
	if root.get_script() != null and (script == null or script.resource_path.is_empty() or "::" in script.resource_path):
		return {"error": "The scene's script is not in a file (built-in script). Save it to a .gd file, then press again."}
	var path := script_path(root)
	var method := method_of(node, info[0])
	var source: String
	if script:
		source = script.source_code
	elif FileAccess.file_exists(path):
		# There is another script with the same name; do not overwrite it.
		var number := 2
		while FileAccess.file_exists("%s_%d.gd" % [path.get_basename(), number]):
			number += 1
		path = "%s_%d.gd" % [path.get_basename(), number]
		source = _start(root)
	else:
		source = _start(root)
	var line := _line_of(source, method)
	if line < 0:
		source = source.rstrip("\n") + "\n\n\n## Runs when %s %s.\nfunc %s(%s) -> void:\n\tprint(\"%s %s\")\n" % [node.name, info[2], method, info[1], node.name, info[2]]
		line = _line_of(source, method)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"error": "Could not write the script: " + path}
	file.store_string(source)
	file.close()
	if script == null:
		script = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		root.set_script(script)
	else:
		script.source_code = source
		script.reload(true)
	var target := Callable(root, method)
	if not node.is_connected(info[0], target):
		node.connect(info[0], target, Object.CONNECT_PERSIST)
	return {"script": script, "line": line + 1, "method": method, "path": path}


static func _start(root: Node) -> String:
	return "extends %s\n## Script of the %s scene. The UI Kit's Write code button adds functions here.\n" % [root.get_class(), root.scene_file_path.get_file()]


## First line inside the function (counted from 0); -1 if missing.
static func _line_of(source: String, method: String) -> int:
	var lines := source.split("\n")
	for i in lines.size():
		if lines[i].begins_with("func %s(" % method):
			return i + 1
	return -1
