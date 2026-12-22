extends Node
## Save.gd (autoload) - persistent settings (ConfigFile) and world save/load (FileAccess).

const SETTINGS_PATH := "user://settings.cfg"
const WORLD_PATH := "user://world.save"

var defaults := {
	"name": "Steve",
	"last_ip": "127.0.0.1",
	"port": 24565,
	"master": 0.8,
	"music": 0.5,
	"sfx": 0.8,
	"fullscreen": false,
	"zoom": 3.0,
	"tts": true,
	"voice": true,
	"ai_backend": 0,                       # 0 auto, 1 local model (NobodyWho), 2 proxy, 3 offline
	"proxy_url": "http://127.0.0.1:8787",
	"model_path": "user://models/model.gguf",
}
var settings := {}
var _cfg := ConfigFile.new()


func _ready() -> void:
	settings = defaults.duplicate()
	if _cfg.load(SETTINGS_PATH) == OK:
		for k in defaults:
			settings[k] = _cfg.get_value("settings", k, defaults[k])
	if settings["name"] == "Steve":
		settings["name"] = "Steve%d" % (randi() % 100)
	apply_display()


func get_s(key: String):
	return settings.get(key, defaults.get(key))


func set_s(key: String, value, persist := true) -> void:
	settings[key] = value
	if persist:
		save_settings()


func save_settings() -> void:
	for k in settings:
		_cfg.set_value("settings", k, settings[k])
	_cfg.save(SETTINGS_PATH)


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)


# ---- world save -------------------------------------------------------------
func has_world() -> bool:
	return FileAccess.file_exists(WORLD_PATH)


func write_world(data: Dictionary) -> bool:
	var f := FileAccess.open(WORLD_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write world: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_var(data)
	f.close()
	return true


func read_world() -> Dictionary:
	if not has_world():
		return {}
	var f := FileAccess.open(WORLD_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = f.get_var()
	f.close()
	return d if d is Dictionary else {}


func delete_world() -> void:
	if has_world():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(WORLD_PATH))
