extends Node

func _ready() -> void:
	var ui = load("res://scenes/main.tscn").instantiate()
	add_child(ui)
	await get_tree().process_frame
	AIService.settings["ai_backend"] = 3
	AIService.settings["tts"] = false
	ui._show_gameplay()
	ui._open_npc_chat("guide")
	await get_tree().process_frame
	ui._send_npc_message(ui.ai_input, "How do I build a house?")
	await get_tree().process_frame
	var ok: bool = AIService.last_reply_source == "Offline fallback" and ui.pending_message_label == null and ui.selected_hotbar_slot == 1
	var texts := []
	for node in ui.chat_log.get_children():
		if node is Label:
			texts.append(node.text)
	ok = ok and "Oak Planks" in str(texts).capitalize()
	print("ROLE4 SMOKE: ", "PASS" if ok else "FAIL", " / ", texts)
	get_tree().quit(0 if ok else 1)
