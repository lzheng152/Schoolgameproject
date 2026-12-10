extends RefCounted

## JSON persistence store for HUD Widget positions, visibility flags, and Widget Lock state.
## Persists to user://ui_layout.json (or a custom path in tests), separate from gameplay saves.

const DEFAULT_PATH: String = "user://ui_layout.json"
const SCHEMA_VERSION: int = 1

var _file_path: String = DEFAULT_PATH
var _widget_lock: bool = true
var _defaults: Dictionary = {}  # widget_id -> { "position": Vector2, "visible": bool }
var _state: Dictionary = {}     # widget_id -> { "position": Vector2, "visible": bool }


func _init(p_path: String = DEFAULT_PATH) -> void:
	_file_path = p_path if not p_path.is_empty() else DEFAULT_PATH


func get_file_path() -> String:
	return _file_path


func register_default(widget_id: String, default_pos: Vector2, default_visible: bool = true) -> void:
	_defaults[widget_id] = {
		"position": default_pos,
		"visible": default_visible,
	}
	if not _state.has(widget_id):
		_state[widget_id] = {
			"position": default_pos,
			"visible": default_visible,
		}


func register_widget(widget: Control) -> void:
	if widget == null:
		return
	var wid: String = String(widget.get("widget_id"))
	if wid.is_empty():
		return
	var def_pos: Vector2 = widget.get("default_position") as Vector2
	var def_vis: bool = bool(widget.get("default_visible"))
	register_default(wid, def_pos, def_vis)


func is_widget_locked() -> bool:
	return _widget_lock


func set_widget_locked(locked: bool) -> void:
	_widget_lock = locked


func get_widget_position(widget_id: String) -> Vector2:
	if _state.has(widget_id):
		return (_state[widget_id] as Dictionary).get("position", Vector2.ZERO) as Vector2
	if _defaults.has(widget_id):
		return (_defaults[widget_id] as Dictionary).get("position", Vector2.ZERO) as Vector2
	return Vector2.ZERO


func set_widget_position(widget_id: String, pos: Vector2) -> void:
	if not _state.has(widget_id):
		_state[widget_id] = {
			"position": pos,
			"visible": is_widget_visible(widget_id),
		}
	else:
		(_state[widget_id] as Dictionary)["position"] = pos


func is_widget_visible(widget_id: String) -> bool:
	if _state.has(widget_id):
		return bool((_state[widget_id] as Dictionary).get("visible", true))
	if _defaults.has(widget_id):
		return bool((_defaults[widget_id] as Dictionary).get("visible", true))
	return true


func set_widget_visible(widget_id: String, vis: bool) -> void:
	if not _state.has(widget_id):
		_state[widget_id] = {
			"position": get_widget_position(widget_id),
			"visible": vis,
		}
	else:
		(_state[widget_id] as Dictionary)["visible"] = vis


func get_widget_ids() -> Array[String]:
	var ids: Array[String] = []
	for key: Variant in _defaults.keys():
		ids.append(String(key))
	for key: Variant in _state.keys():
		var s: String = String(key)
		if not ids.has(s):
			ids.append(s)
	return ids


func apply_to_widget(widget: Control) -> void:
	if widget == null:
		return
	var wid: String = String(widget.get("widget_id"))
	if wid.is_empty():
		return
	widget.visible = is_widget_visible(wid)
	if widget.has_method("set_locked"):
		widget.call("set_locked", _widget_lock)
	if widget.has_method("set_widget_position"):
		widget.call("set_widget_position", get_widget_position(wid), true)
	else:
		widget.position = get_widget_position(wid)


func capture_from_widget(widget: Control) -> void:
	if widget == null:
		return
	var wid: String = String(widget.get("widget_id"))
	if wid.is_empty():
		return
	set_widget_position(wid, widget.position)
	set_widget_visible(wid, widget.visible)


func reset_to_defaults() -> void:
	_widget_lock = true
	_state.clear()
	for wid: Variant in _defaults.keys():
		var def_entry: Dictionary = _defaults[wid] as Dictionary
		_state[String(wid)] = {
			"position": def_entry.get("position", Vector2.ZERO) as Vector2,
			"visible": bool(def_entry.get("visible", true)),
		}


func save_to_disk() -> bool:
	var widgets_payload: Dictionary = {}
	for wid: String in get_widget_ids():
		var pos: Vector2 = get_widget_position(wid)
		widgets_payload[wid] = {
			"x": pos.x,
			"y": pos.y,
			"visible": is_widget_visible(wid),
		}
	var payload: Dictionary = {
		"version": SCHEMA_VERSION,
		"widget_lock": _widget_lock,
		"widgets": widgets_payload,
	}
	var json_text: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(_file_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_text)
	file.close()
	return true


func load_from_disk() -> bool:
	if not FileAccess.file_exists(_file_path):
		reset_to_defaults()
		return false
	var file: FileAccess = FileAccess.open(_file_path, FileAccess.READ)
	if file == null:
		reset_to_defaults()
		return false
	var raw: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var err: Error = json.parse(raw)
	if err != OK or not (json.data is Dictionary):
		reset_to_defaults()
		return false

	var data: Dictionary = json.data as Dictionary
	reset_to_defaults()

	if data.has("widget_lock") and data["widget_lock"] is bool:
		_widget_lock = bool(data["widget_lock"])

	var widgets_raw: Variant = data.get("widgets", null)
	if widgets_raw is Dictionary:
		var widgets_dict: Dictionary = widgets_raw as Dictionary
		for key: Variant in widgets_dict.keys():
			var wid: String = String(key)
			var entry_raw: Variant = widgets_dict[key]
			if not (entry_raw is Dictionary):
				continue
			var entry: Dictionary = entry_raw as Dictionary
			var base_pos: Vector2 = get_widget_position(wid)
			var px: float = float(entry["x"]) if (entry.has("x") and (entry["x"] is float or entry["x"] is int)) else base_pos.x
			var py: float = float(entry["y"]) if (entry.has("y") and (entry["y"] is float or entry["y"] is int)) else base_pos.y
			var vis: bool = bool(entry["visible"]) if (entry.has("visible") and entry["visible"] is bool) else is_widget_visible(wid)
			_state[wid] = {
				"position": Vector2(px, py),
				"visible": vis,
			}

	return true


func delete_file() -> bool:
	if not FileAccess.file_exists(_file_path):
		return false
	var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(_file_path))
	return err == OK
