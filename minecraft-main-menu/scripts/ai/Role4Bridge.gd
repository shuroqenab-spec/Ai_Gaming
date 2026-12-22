extends Node
## Role 4: connect the existing NPC screen to Golem without changing gameplay.
var ui
var status_label: Label
var voice_recording := false

func _ready() -> void:
	ui = get_parent()
	ui.npc_message_requested.connect(_on_message)
	AIService.reply_ready.connect(_on_reply)
	AIService.status_changed.connect(_on_status)
	AIService.transcript_ready.connect(_on_transcript)

func add_controls(parent: VBoxContainer) -> void:
	status_label = Label.new()
	status_label.text = "Golem · " + AIService.backend_name()
	parent.add_child(status_label)
	var row := HBoxContainer.new()
	parent.add_child(row)
	var mode := OptionButton.new()
	for name in ["Auto", "Local Qwen", "HTTP Proxy", "Offline"]:
		mode.add_item(name)
	mode.selected = int(AIService.get_s("ai_backend"))
	mode.item_selected.connect(func(index: int):
		AIService.set_s("ai_backend", index)
		AIService.check_proxy()
		_on_status(""))
	row.add_child(mode)
	var url := LineEdit.new()
	url.text = str(AIService.get_s("proxy_url"))
	url.placeholder_text = "Proxy URL"
	url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url.text_submitted.connect(func(value: String):
		AIService.set_s("proxy_url", value.strip_edges())
		AIService.check_proxy())
	row.add_child(url)
	var speech := CheckBox.new()
	speech.text = "Speak replies"
	speech.button_pressed = bool(AIService.get_s("tts"))
	speech.toggled.connect(func(on: bool): AIService.set_s("tts", on))
	row.add_child(speech)
	var voice := Button.new()
	voice.text = "Hold to speak"
	voice.button_down.connect(func():
		if not voice_recording and not AIService.busy:
			voice_recording = AIService.start_recording()
			if voice_recording:
				_on_status("Listening…"))
	voice.button_up.connect(stop_voice)
	parent.add_child(voice)

func stop_voice() -> void:
	if voice_recording:
		voice_recording = false
		AIService.stop_recording_and_transcribe()

func game_context() -> Dictionary:
	var inventory := {}
	var names: Array = ui._block_names()
	for i in range(8):
		inventory[names[i]] = ui.world.get_inventory_count(ui.HOTBAR_BLOCK_TYPES[i])
	return {"world": GameManager.world_name,
		"inventory": inventory,
		"selected": names[ui.selected_hotbar_slot],
		"health": ui.world.get_player_health(),
		"max_health": ui.world.get_player_max_health()}

func _on_message(_npc_id: String, message: String) -> void:
	AIService.ask(message, game_context())

func _on_reply(text: String, action: Dictionary) -> void:
	if ui.current_screen != "npc_chat":
		return
	ui.report_npc_response(ui.current_npc_id, text)
	var selection := str(action.get("select", "none")).to_lower()
	for i in range(8):
		if ui._block_names()[i].to_lower() == selection and ui.world.get_inventory_count(ui.HOTBAR_BLOCK_TYPES[i]) > 0:
			ui.selected_hotbar_slot = i
			ui._update_hotbar_selection()
			break
	_on_status("Reply: " + AIService.last_reply_source)

func _on_status(message: String) -> void:
	if ui.current_screen == "npc_chat" and is_instance_valid(status_label):
		status_label.text = message if not message.is_empty() else "Golem · " + AIService.backend_name()

func _on_transcript(text: String) -> void:
	if ui.current_screen == "npc_chat" and not AIService.busy and is_instance_valid(ui.ai_input):
		ui._send_npc_message(ui.ai_input, text)
