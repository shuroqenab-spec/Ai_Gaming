class_name ChatPanel
extends VBoxContainer
## Team chat (relayed through the host) + private AI Guide chat in one panel.

signal opened
signal closed
signal ai_select(block_name: String)

var is_open := false
var mode := 0                 # 0 team chat, 1 AI guide
var log_label: RichTextLabel
var input: LineEdit
var mode_btn: Button
var status: Label
var fade := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(430, 0)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.fit_content = false
	log_label.custom_minimum_size = Vector2(430, 110)
	log_label.add_theme_font_size_override("normal_font_size", 14)
	log_label.add_theme_stylebox_override("normal", UITheme.box(Color(0, 0, 0, 0.38), Color(0, 0, 0, 0), 0, 4, 6))
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_label)
	status = UITheme.label("", 13, Constants.C_MUTED)
	add_child(status)
	var row := HBoxContainer.new()
	mode_btn = Button.new()
	mode_btn.pressed.connect(func(): _set_mode(1 - mode))
	row.add_child(mode_btn)
	input = LineEdit.new()
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.max_length = 140
	input.text_submitted.connect(_submit)
	input.gui_input.connect(func(e):
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			close()
			accept_event())
	row.add_child(input)
	add_child(row)
	row.visible = false
	set_meta("row", row)
	Net.chat_received.connect(_on_chat)
	AIService.reply_ready.connect(_on_ai_reply)
	AIService.status_changed.connect(_on_status)
	AIService.transcript_ready.connect(_on_transcript)
	add_chat("[color=#9a9ac0]Enter = team chat   T = ask the AI Golem   Esc = close[/color]")
	_set_mode(0)


func _process(delta: float) -> void:
	fade = maxf(0.0, fade - delta)
	log_label.modulate.a = 1.0 if is_open else clampf(fade, 0.0, 1.0)
	status.visible = is_open or status.text != ""


func open(m: int) -> void:
	is_open = true
	_set_mode(m)
	get_meta("row").visible = true
	log_label.modulate.a = 1.0
	input.clear()
	input.grab_focus()
	opened.emit()


func close() -> void:
	is_open = false
	get_meta("row").visible = false
	input.release_focus()
	fade = 4.0
	closed.emit()


func _set_mode(m: int) -> void:
	mode = m
	mode_btn.text = "Team" if m == 0 else "Golem AI"
	input.placeholder_text = "Message the team..." if m == 0 else "Ask Golem (%s)..." % AIService.backend_name()
	if is_open:
		input.grab_focus()


func add_chat(bb: String) -> void:
	log_label.append_text(bb + "\n")
	fade = 7.0


func _on_chat(sender: String, text: String, kind: int) -> void:
	text = text.replace("[", "[lb]")
	if kind == 1:
		add_chat("[color=#f5c542]* %s[/color]" % text)
	else:
		add_chat("[color=#5fd068]<%s>[/color] %s" % [sender.replace("[", ""), text])
		Sfx.play("msg", false)


func _submit(text: String) -> void:
	text = text.strip_edges()
	input.clear()
	if text.is_empty():
		close()
		return
	var ask_ai := mode == 1
	if text.begins_with("/ai "):
		ask_ai = true
		text = text.substr(4)
	if ask_ai:
		_ask_ai(text)
	else:
		Net.chat_to_server.rpc_id(1, text)
	input.grab_focus()


func _ask_ai(text: String) -> void:
	add_chat("[color=#7ab8ff]You -> Golem:[/color] %s" % text.replace("[", "[lb]"))
	AIService.ask(text, Net.game.ai_context())


func _on_ai_reply(say: String, action: Dictionary) -> void:
	add_chat("[color=#f5c542][b]Golem:[/b][/color] %s" % say.replace("[", "[lb]"))
	Sfx.play("msg", false)
	var sel := str(action.get("select", "none"))
	if sel != "" and sel.to_lower() != "none":
		ai_select.emit(sel)


func _on_status(t: String) -> void:
	status.text = t


func _on_transcript(text: String) -> void:
	add_chat("[color=#9a9ac0](voice) heard:[/color] %s" % text.replace("[", "[lb]"))
	_ask_ai(text)
