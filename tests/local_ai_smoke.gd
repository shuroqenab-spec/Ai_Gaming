extends Node
## Run with a desktop display after installing the local models.

func _ready() -> void:
	Save.set_s("ai_backend", 2, false)
	Save.set_s("proxy_url", "http://127.0.0.1:8787", false)
	AIService.check_proxy()
	for i in range(120):
		if AIService.proxy_alive:
			break
		await get_tree().create_timer(1.0).timeout
	if not AIService.proxy_alive or not AIService.local_proxy:
		print("LOCAL AI SMOKE FAILED: service did not become ready")
		get_tree().quit(1)
		return
	AIService.reply_ready.connect(_on_reply, CONNECT_ONE_SHOT)
	AIService.ask("How do I craft a pickaxe?", {})
	await get_tree().create_timer(95.0).timeout
	print("LOCAL AI SMOKE FAILED: response timeout")
	get_tree().quit(1)


func _on_reply(say: String, _action: Dictionary) -> void:
	print("LOCAL AI SMOKE RESPONSE: ", say)
	var model_answered := not AIService.cache.is_empty()
	if not model_answered:
		print("LOCAL AI SMOKE FAILED: received an offline fallback")
	get_tree().quit(0 if model_answered and not say.strip_edges().is_empty() else 1)
