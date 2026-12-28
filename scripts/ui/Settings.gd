class_name SettingsPanel
extends PanelContainer
## Reusable settings panel (main menu + pause menu). Everything persists via Save (ConfigFile).

signal closed


func _ready() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(460, 0)
	add_child(v)
	v.add_child(UITheme.label("Settings", 26, Constants.C_GOLD))

	var name_edit := LineEdit.new()
	name_edit.text = str(Save.get_s("name"))
	name_edit.max_length = 16
	name_edit.text_changed.connect(func(t): Save.set_s("name", t.strip_edges()))
	_row(v, "Player name", name_edit)

	_slider(v, "Master volume", "master", 0.0, 1.0, 0.05, true)
	_slider(v, "Music volume", "music", 0.0, 1.0, 0.05, true)
	_slider(v, "SFX volume", "sfx", 0.0, 1.0, 0.05, true)
	_slider(v, "Camera zoom", "zoom", 2.0, 5.0, 0.25, false)

	var fs := CheckBox.new()
	fs.text = "Fullscreen"
	fs.button_pressed = bool(Save.get_s("fullscreen"))
	fs.toggled.connect(func(on):
		Save.set_s("fullscreen", on)
		Save.apply_display())
	v.add_child(fs)

	v.add_child(HSeparator.new())
	v.add_child(UITheme.label("AI Guide", 18, Constants.C_ACCENT))
	var ob := OptionButton.new()
	for t in ["Auto (NobodyWho first)", "NobodyWho (local GGUF)", "HTTP proxy (local or cloud)", "Offline persona"]:
		ob.add_item(t)
	ob.selected = int(Save.get_s("ai_backend"))
	ob.item_selected.connect(func(i): Save.set_s("ai_backend", i))
	_row(v, "Backend", ob)
	var model := LineEdit.new()
	model.text = str(Save.get_s("model_path"))
	model.placeholder_text = "Path to a .gguf model"
	model.text_changed.connect(func(t): Save.set_s("model_path", t.strip_edges()))
	_row(v, "GGUF path", model)
	var proxy := LineEdit.new()
	proxy.text = str(Save.get_s("proxy_url"))
	proxy.text_changed.connect(func(t): Save.set_s("proxy_url", t.strip_edges()))
	_row(v, "Proxy URL", proxy)
	var tts := CheckBox.new()
	tts.text = "Speak Golem's replies (text-to-speech)"
	tts.button_pressed = bool(Save.get_s("tts"))
	tts.toggled.connect(func(on): Save.set_s("tts", on))
	v.add_child(tts)
	var vc := CheckBox.new()
	vc.text = "Hold V to talk to Golem (local speech recognition)"
	vc.button_pressed = bool(Save.get_s("voice"))
	vc.toggled.connect(func(on): Save.set_s("voice", on))
	v.add_child(vc)

	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func():
		Sfx.play("click", false)
		closed.emit())
	v.add_child(back)


func _row(parent: Control, text: String, ctrl: Control) -> void:
	var h := HBoxContainer.new()
	var l := UITheme.label(text, 15, Constants.C_MUTED)
	l.custom_minimum_size = Vector2(140, 0)
	h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctrl)
	parent.add_child(h)


func _slider(parent: Control, text: String, key: String, lo: float, hi: float, step: float, audio: bool) -> void:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Save.get_s(key))
	s.custom_minimum_size = Vector2(0, 20)
	s.value_changed.connect(func(val):
		Save.set_s(key, val)
		if audio:
			Sfx.apply_volumes())
	_row(parent, text, s)
