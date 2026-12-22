# Role 4 — AI Integration (Mohamed Shalabi, 12220159)

This contribution adapts the existing Role 4 Golem service from the combined
Blockforge project to the Ashlar main-branch project. It preserves the UI,
world, inventory and networking responsibilities of the other roles.
The assistant is connected to Ashlar's existing NPC request/reply signals.

## Features
- Golem persona and a version-appropriate system prompt with current health,
  inventory and selected blocks.
- Asynchronous Godot HTTPRequest to a Python LLM proxy, bounded history,
  context-aware cache, rate limits, timeout, backoff, and offline answers.
- Optional local Qwen (llama.cpp), cloud provider through the Python proxy
  (keys in server environment only), and optional voice via Vosk and system TTS.
- Suggested block selection only when the item exists in the player's hotbar.
- E or T opens the guide, the backend selector and proxy URL are in the guide.
  Submit the URL with Enter to save it. Hold the voice button to record.
  The reply status distinguishes LLM, cached, and offline answers.

## Run
Open this existing Godot project and press F5. Play Solo and press E or T.
Choose Offline for a no-network demonstration.

For real local LLM on Windows x64 with Python installed, from the project root:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\backend\setup_local.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\backend\start_local.ps1
```
Wait for readiness, set Auto or Local Qwen, use http://127.0.0.1:8787.
The models are downloaded separately and are not committed. The voice model
recognizes English. Enable the microphone for voice and tick Speak replies
for text-to-speech. Keep the terminal running while playing.
For cloud mode set the server-side environment variables described in
`backend/proxy.py`, start the proxy and choose HTTP Proxy.

## Checks
- `godot --headless --path . res://tests/role4_smoke.tscn` tests the real
  UI-to-service path in offline mode and suggested hotbar selection.
- Run `python tests/mock_role4_proxy.py` in one terminal, then
  `godot --headless --path . res://tests/role4_proxy_smoke.tscn` in another.
  This tests HTTP request, JSON result, signal, and response caching with a fake
  server (not an actual model).
- The actual external model and voice hardware still need desktop testing.
