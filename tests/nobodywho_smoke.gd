extends Node

func _ready() -> void:
	Save.set_s("ai_backend", 1, false)
	print("NobodyWho backend: ", AIService.backend_name())
	if AIService.backend_name() != "NobodyWho (local)":
		get_tree().quit(1)
		return
	AIService.reply_ready.connect(_on_reply, CONNECT_ONE_SHOT)
	AIService.ask("How do I craft a pickaxe?", {})
	await get_tree().create_timer(180.0).timeout
	print("NobodyWho smoke test timed out")
	get_tree().quit(1)

func _on_reply(say: String, _action: Dictionary) -> void:
	print("NobodyWho response: ", say)
	var passed: bool = AIService._local_ready and not AIService.cache.is_empty() and not say.strip_edges().is_empty()
	print("NobodyWho smoke test: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
