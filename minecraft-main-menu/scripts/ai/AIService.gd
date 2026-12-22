extends Node
## Role 4 original service adapted to the Ashlar main branch by its integrations.
## Backends (Settings > AI backend):
##   0 Auto   : local NobodyWho model if the plugin + GGUF exist, else HTTP proxy, else offline persona
##   1 Local  : NobodyWho plugin running a GGUF model on the player's machine (no key, no network)
##   2 Proxy  : HTTPRequest -> backend/proxy.py (API key lives ONLY on the proxy, never in the client)
##   3 Offline: rule-based persona (also the automatic fallback on timeout/error)
## Cost control: response cache, short max tokens, short history, min interval + per-minute cap.
## Voice: system TTS and microphone capture -> local Vosk on the proxy.

signal reply_ready(say: String, action: Dictionary)
signal status_changed(text: String)
signal transcript_ready(text: String)

const SYSTEM_PROMPT := """You are Golem, a friendly stone guide inside Ashlar, a 2D block-building game.
Help the player with controls, mining, placing blocks and survival. The current game supports grass, dirt, stone, sand, oak planks, oak logs, leaves and glass. A/D move, Space or W jumps, left click mines and right click places the selected block. Keys 1–9 select hotbar slots; E or T opens the guide. Building requires blocks in inventory; falling too fast damages the player. Use the supplied live inventory and health. Do not claim unsupported recipes, enemies, day/night cycles or features.
Stay in character, be cheerful, never exceed 40 words.
Reply only with JSON: {"say":"your reply","select":"exact inventory item name worth holding, or none"}"""

const SETTINGS_FILE := "user://role4_ai.cfg"
var settings := {"ai_backend": 0, "proxy_url": "http://127.0.0.1:8787", "tts": false, "model_path": "user://models/model.gguf"}
var last_reply_source := ""

func get_s(key: String) -> Variant:
	return settings.get(key)

func set_s(key: String, value: Variant) -> void:
	settings[key] = value
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("ai", k, settings[k])
	cfg.save(SETTINGS_FILE)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_FILE) == OK:
		for k in settings:
			settings[k] = cfg.get_value("ai", k, settings[k])

const MAX_PER_MINUTE := 15
const MIN_INTERVAL := 1.2
const REQUEST_TIMEOUT := 90.0

var history: Array = []            # [{"role","content"}], trimmed
var cache := {}
var busy := false
var proxy_down_until := 0.0
var _sent_times: Array = []
var _last_time := 0.0
var _http: HTTPRequest
var _health: HTTPRequest
var proxy_alive := false
var local_proxy := false
var _stt_http: HTTPRequest
var _local_model: Object = null
var _local_chat: Object = null
var _local_ready := false
var _pending_key := ""
var _rec_effect: AudioEffectRecord = null
var _mic: AudioStreamPlayer = null
var _model_pid := -1
var _proxy_pid := -1
var _local_start_attempted := false


func _ready() -> void:
	_load_settings()
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_http_done)
	_stt_http = HTTPRequest.new()
	_stt_http.timeout = 30.0
	add_child(_stt_http)
	_stt_http.request_completed.connect(_on_stt_done)
	_health = HTTPRequest.new()
	_health.timeout = 2.0
	add_child(_health)
	_health.request_completed.connect(_on_health_done)
	var t := Timer.new()
	t.wait_time = 3.0
	t.autostart = true
	t.timeout.connect(check_proxy)
	add_child(t)
	check_proxy()


func _on_health_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	proxy_alive = result == HTTPRequest.RESULT_SUCCESS and code == 200
	local_proxy = false
	if proxy_alive:
		var info = JSON.parse_string(body.get_string_from_utf8())
		if info is Dictionary and info.has("ready"):
			proxy_alive = bool(info["ready"])
		local_proxy = info is Dictionary and bool(info.get("local", false))
	elif not _local_start_attempted:
		_start_local_services()


func _start_local_services() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_name() != "Windows":
		return
	if int(get_s("ai_backend")) not in [0, 1, 2]:
		return
	if str(get_s("proxy_url")).rstrip("/") != "http://127.0.0.1:8787":
		return
	var base := ProjectSettings.globalize_path("res://backend") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("backend")
	var server := base.path_join("models/llama-cpu/llama-server.exe")
	var model := base.path_join("models/qwen2.5-1.5b-instruct-q4_k_m.gguf")
	var python := base.path_join(".venv/Scripts/python.exe")
	var proxy := base.path_join("proxy.py")
	if not FileAccess.file_exists(server) or not FileAccess.file_exists(model) or not FileAccess.file_exists(python) or not FileAccess.file_exists(proxy):
		_local_start_attempted = true
		return
	_local_start_attempted = true
	_model_pid = OS.create_process(server, PackedStringArray(["-m", model, "--host", "127.0.0.1", "--port", "8089", "--alias", "qwen-local", "-c", "2048", "-ngl", "0"]))
	if _model_pid <= 0:
		push_warning("Could not start the local model server.")
		return
	_proxy_pid = OS.create_process(python, PackedStringArray([proxy, "--local-model-url", "http://127.0.0.1:8089/v1"]))
	if _proxy_pid <= 0:
		OS.kill(_model_pid)
		_model_pid = -1
		push_warning("Could not start the local AI proxy.")


func _exit_tree() -> void:
	if _proxy_pid > 0 and OS.is_process_running(_proxy_pid):
		OS.kill(_proxy_pid)
	if _model_pid > 0 and OS.is_process_running(_model_pid):
		OS.kill(_model_pid)


func check_proxy() -> void:
	var url := str(get_s("proxy_url")).rstrip("/")
	if url == "" or DisplayServer.get_name() == "headless" or _health.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_health.request(url + "/health")


# ---- public API ------------------------------------------------------------------
func backend_name() -> String:
	match _resolve_backend():
		1: return "Local model"
		2: return "Local Qwen" if local_proxy else "HTTP proxy"
	return "Offline mode"


func ask(question: String, ctx: Dictionary) -> void:
	question = question.strip_edges().left(200)
	if question.is_empty():
		return
	if busy:
		status_changed.emit("Golem is still thinking...")
		return
	var key := question.to_lower() + "|" + JSON.stringify(ctx) + "|" + str(get_s("ai_backend"))
	if cache.has(key):
		_finish(cache[key], key, false, "Cache")
		return
	var now := Time.get_ticks_msec() / 1000.0
	_sent_times = _sent_times.filter(func(t): return now - t < 60.0)
	if (_last_time > 0.0 and now - _last_time < MIN_INTERVAL) or _sent_times.size() >= MAX_PER_MINUTE:
		_finish(_offline_reply(question, ctx), key, false)
		status_changed.emit("Rate limit reached - answering from memory.")
		return
	_last_time = now
	_sent_times.append(now)
	_pending_key = key
	var prompt := "Game state: %s\nPlayer says: %s" % [JSON.stringify(ctx), question]
	match _resolve_backend():
		1:
			_ask_local(prompt, question, ctx)
		2:
			_ask_proxy(prompt, question, ctx)
		_:
			_finish(_offline_reply(question, ctx), key, false)


func speak(text: String) -> void:
	if not get_s("tts") or DisplayServer.get_name() == "headless":
		return
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if voices.is_empty():
		voices = DisplayServer.tts_get_voices()
	if voices.is_empty():
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, voices[0], 70, 1.1, 1.0)


# ---- backend selection ---------------------------------------------------------------
func _resolve_backend() -> int:
	var pref := int(get_s("ai_backend"))
	var now := Time.get_ticks_msec() / 1000.0
	var proxy_ok := str(get_s("proxy_url")) != "" and now > proxy_down_until and (pref == 2 or proxy_alive)
	match pref:
		1:
			return 2 if proxy_ok and local_proxy else 3
		2:
			return 2 if proxy_ok else 3
		3:
			return 3
	if proxy_ok:
		return 2
	return 3


# ---- local (NobodyWho) ---------------------------------------------------------------
func _ask_local(prompt: String, question: String, ctx: Dictionary) -> void:
	if not _local_ready and not _setup_local():
		_finish(_offline_reply(question, ctx), _pending_key, false)
		return
	busy = true
	status_changed.emit("Golem is thinking...")
	_local_chat.call("say", prompt)
	# watchdog: never leave the player hanging
	get_tree().create_timer(REQUEST_TIMEOUT * 2.0).timeout.connect(func():
		if busy and _local_ready:
			busy = false
			_finish(_offline_reply(question, ctx), _pending_key, false))


func _setup_local() -> bool:
	if not ClassDB.class_exists("NobodyWhoChat") or not ClassDB.class_exists("NobodyWhoModel"):
		return false
	_local_model = ClassDB.instantiate("NobodyWhoModel")
	_local_model.set("model_path", ProjectSettings.globalize_path(str(get_s("model_path"))))
	add_child(_local_model)
	_local_chat = ClassDB.instantiate("NobodyWhoChat")
	_local_chat.set("model_node", _local_model)
	_local_chat.set("system_prompt", SYSTEM_PROMPT)
	add_child(_local_chat)
	_local_chat.connect("response_finished", _on_local_done)
	if _local_chat.has_method("start_worker"):
		_local_chat.call("start_worker")
	_local_ready = true
	return true


func _on_local_done(text: String) -> void:
	if not busy:
		return
	busy = false
	_finish(_parse(text), _pending_key, true)


# ---- proxy (HTTPRequest) ---------------------------------------------------------------
func _ask_proxy(prompt: String, question: String, ctx: Dictionary) -> void:
	history.append({"role": "user", "content": prompt})
	if history.size() > 6:
		history = history.slice(history.size() - 6)
	while history.size() > 0 and history[0]["role"] != "user":
		history.pop_front()
	var body := JSON.stringify({"system": SYSTEM_PROMPT, "messages": history, "max_tokens": 160})
	var url := str(get_s("proxy_url")).rstrip("/") + "/chat"
	busy = true
	status_changed.emit("Golem is thinking...")
	_last_question = question
	_last_ctx = ctx
	var err := _http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_proxy_failed()


var _last_question := ""
var _last_ctx := {}


func _on_http_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not busy:
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_proxy_failed()
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not (data is Dictionary) or not data.has("text"):
		_proxy_failed()
		return
	busy = false
	history.append({"role": "assistant", "content": str(data["text"])})
	_finish(_parse(str(data["text"])), _pending_key, true)


func _proxy_failed() -> void:
	busy = false
	if history.size() > 0 and history[-1]["role"] == "user":
		history.pop_back()
	proxy_down_until = Time.get_ticks_msec() / 1000.0 + 30.0     # back off for 30 s
	status_changed.emit("AI server unreachable - using offline Golem.")
	_finish(_offline_reply(_last_question, _last_ctx), _pending_key, false)


# ---- result handling ---------------------------------------------------------------------
func _parse(text: String) -> Dictionary:
	var a := text.find("{")
	var b := text.rfind("}")
	if a != -1 and b > a:
		var d = JSON.parse_string(text.substr(a, b - a + 1))
		if d is Dictionary and d.has("say"):
			var selection = d.get("select", "none")
			return {"say": str(d["say"]).left(300), "select": str(selection) if selection != null else "none"}
	return {"say": text.strip_edges().left(300), "select": "none"}


func _finish(r: Dictionary, key: String, cacheable: bool, source := "") -> void:
	last_reply_source = source if not source.is_empty() else ("LLM" if cacheable else "Offline fallback")
	if cacheable:
		cache[key] = r
		if cache.size() > 60:
			cache.erase(cache.keys()[0])
	status_changed.emit("")
	reply_ready.emit(r["say"], {"select": r.get("select", "none")})
	speak(r["say"])


func _offline_reply(q: String, ctx: Dictionary) -> Dictionary:
	var s := q.to_lower()
	var say := "Hi, friend! Mine blocks with left click, choose one with 1–9 and place it with right click."
	var sel := "none"
	if _has(s, ["hello", "hi ", "hey", "who are you"]):
		say = "I'm Golem, your stone guide! Ask me about building, movement, mining or health."
	elif _has(s, ["health", "hurt", "fall", "damage"]):
		say = "Your health is %s/%s. Falls at high speed hurt, so build safe steps down." % [ctx.get("health", "?"), ctx.get("max_health", "?")]
	elif _has(s, ["inventory", "items", "blocks", "how many"]):
		var inventory: Dictionary = ctx.get("inventory", {})
		var parts := PackedStringArray()
		for item in inventory:
			parts.append("%s: %s" % [item, inventory[item]])
		say = "Your inventory: " + (", ".join(parts) if not parts.is_empty() else "empty")
	elif _has(s, ["craft", "diamond", "iron", "gold", "furnace", "zombie", "torch", "pickaxe"]):
		say = "Those features are not available in this version of Ashlar. You can mine and place the eight supported block types."
	elif _has(s, ["house", "build", "shelter", "base"]):
		say = "Use stone or oak planks for walls and glass for windows. Select a block from your hotbar and right click to place it."
		sel = "Oak Planks"
	elif _has(s, ["mine", "wood", "stone", "dig"]):
		say = "Move within reach of a block and left click to mine it. Mined blocks go into your inventory."
	elif _has(s, ["move", "jump", "control", "help", "how"]):
		say = "A/D move, Space or W jumps, left click mines, right click places, 1–9 chooses a block, E or T opens this guide."
	return {"say": say, "select": sel}


func _has(s: String, words: Array) -> bool:
	for w in words:
		if s.contains(w):
			return true
	return false


# ---- voice input (STT) ----------------------------------------------------------------------
func start_recording() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if _rec_effect == null:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Record")
		AudioServer.set_bus_volume_db(idx, -80.0)     # capture happens before the volume stage
		_rec_effect = AudioEffectRecord.new()
		_rec_effect.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(idx, _rec_effect)
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = "Record"
		add_child(_mic)
	if not _mic.playing:
		_mic.play()
	_rec_effect.set_recording_active(true)
	return true


func stop_recording_and_transcribe() -> void:
	if _rec_effect == null or not _rec_effect.is_recording_active():
		return
	_rec_effect.set_recording_active(false)
	_mic.stop()
	var wav := _rec_effect.get_recording()
	if wav == null or wav.data.size() < 8000:
		status_changed.emit("Didn't catch that.")
		return
	var path := "user://voice.wav"
	if wav.save_to_wav(path) != OK:
		status_changed.emit("Could not save microphone recording.")
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	var url := str(get_s("proxy_url")).rstrip("/") + "/stt"
	status_changed.emit("Transcribing...")
	if _stt_http.request_raw(url, ["Content-Type: audio/wav"], HTTPClient.METHOD_POST, bytes) != OK:
		status_changed.emit("Voice needs the proxy server (see README).")


func _on_stt_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		status_changed.emit("Voice unavailable. Start the local proxy with backend/.venv Python and check the Vosk model.")
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if d is Dictionary and str(d.get("text", "")).strip_edges() != "":
		status_changed.emit("")
		transcript_ready.emit(str(d["text"]).strip_edges())
	else:
		status_changed.emit("Didn't catch that.")
