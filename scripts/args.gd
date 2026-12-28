extends Node
## Command line options, given after a bare "--".
## Example: godot --path . -- --join=100.64.0.5 --name=Sam

var values: Dictionary = {}


func _init() -> void:
	for raw in OS.get_cmdline_user_args():
		var text := raw.trim_prefix("--")
		var eq := text.find("=")
		if eq < 0:
			values[text] = "1"
		else:
			values[text.substr(0, eq)] = text.substr(eq + 1)


func has(key: String) -> bool:
	return values.has(key)


func text(key: String, fallback := "") -> String:
	return values.get(key, fallback)


func number(key: String, fallback := 0.0) -> float:
	return float(values[key]) if values.has(key) else fallback
