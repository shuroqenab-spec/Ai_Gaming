extends Node
var calls := 0
var ok := true

func _ready() -> void:
	AIService.settings["ai_backend"] = 2
	AIService.settings["proxy_url"] = "http://127.0.0.1:18787"
	AIService.settings["tts"] = false
	AIService.reply_ready.connect(_on_reply)
	AIService.ask("What can I build?", {"inventory": {"Oak Planks": 32}})
	await get_tree().create_timer(6.0).timeout
	print("ROLE4 PROXY SMOKE: FAIL / timeout")
	get_tree().quit(1)

func _on_reply(text: String, action: Dictionary) -> void:
	calls += 1
	ok = ok and text == "Build a shelter." and action.get("select") == "Oak Planks"
	if calls == 1:
		ok = ok and AIService.last_reply_source == "LLM"
		AIService.ask("What can I build?", {"inventory": {"Oak Planks": 32}})
	elif calls == 2:
		ok = ok and AIService.last_reply_source == "Cache"
		print("ROLE4 PROXY SMOKE: ", "PASS" if ok else "FAIL")
		get_tree().quit(0 if ok else 1)
