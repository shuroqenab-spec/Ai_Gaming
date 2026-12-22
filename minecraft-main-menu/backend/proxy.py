#!/usr/bin/env python3
"""
Blockforge AI proxy - keeps API keys OUT of the game client.

  POST /chat  {"system": str, "messages": [{"role","content"}], "max_tokens": int} -> {"text": str}
  POST /stt   raw audio/wav body                                                   -> {"text": str}   (local Vosk)
  GET  /health

Environment:
  ANTHROPIC_API_KEY   Claude for /chat (paid), OR use one of the free options below
  GEMINI_API_KEY      FREE: key from aistudio.google.com/apikey (default model gemini-2.5-flash,
                      change with LLM_MODEL if Google renamed it)
  LLM_API_KEY + LLM_BASE_URL + LLM_MODEL   any other OpenAI-compatible provider (Groq, OpenRouter...)
  ANTHROPIC_MODEL     optional (default: claude-haiku-5-5)
  /stt uses the optional local Vosk installation in backend/models.
  PORT                optional (default 8787)
  RATE_PER_MIN        optional per-IP limit (default 30)

Run:  python3 backend/proxy.py        (standard library only, no pip install needed)
"""
import argparse, json, os, time, urllib.request, urllib.error
from collections import defaultdict, deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("PORT", "8787"))
MODEL = os.environ.get("ANTHROPIC_MODEL", "claude-haiku-5-5")
RATE = int(os.environ.get("RATE_PER_MIN", "30"))
MAX_TOKENS_CAP = 200          # cost control: clamp whatever the client asks for
hits = defaultdict(deque)
LOCAL_MODEL_URL = ""


def limited(ip):
    now = time.time()
    q = hits[ip]
    while q and now - q[0] > 60:
        q.popleft()
    if len(q) >= RATE:
        return True
    q.append(now)
    return False


def post_json(url, headers, payload, timeout=20):
    req = urllib.request.Request(url, json.dumps(payload).encode(), headers, method="POST")
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read())


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path != "/health":
            return self._send(404, {"error": "not found"})
        ready = True
        if LOCAL_MODEL_URL:
            try:
                with urllib.request.urlopen(LOCAL_MODEL_URL.removesuffix("/v1") + "/health", timeout=1) as r:
                    ready = json.loads(r.read()).get("status") == "ok"
            except (OSError, ValueError):
                ready = False
        self._send(200, {"ok": True, "ready": ready, "model": "qwen-local" if LOCAL_MODEL_URL else MODEL,
                         "local": bool(LOCAL_MODEL_URL)})

    def do_POST(self):
        if limited(self.client_address[0]):
            return self._send(429, {"error": "rate limited"})
        n = int(self.headers.get("Content-Length", 0))
        if n > 4_000_000:
            return self._send(413, {"error": "too large"})
        raw = self.rfile.read(n)
        try:
            if self.path == "/chat":
                return self._chat(json.loads(raw))
            if self.path == "/stt":
                return self._stt(raw)
        except urllib.error.HTTPError as e:
            try:   # print Anthropic's reason on THIS console only (never sent to the game client)
                print("UPSTREAM ERROR", e.code, e.read().decode("utf-8", "replace")[:500], flush=True)
            except Exception:
                pass
            return self._send(502, {"error": "upstream %d" % e.code})
        except Exception as e:  # never leak stack traces / keys to the client
            return self._send(500, {"error": type(e).__name__})
        self._send(404, {"error": "not found"})

    def _chat_openai_compat(self, req, key, base, model):
        msgs = [m for m in req.get("messages", []) if m.get("role") in ("user", "assistant")][-6:]
        msgs = [{"role": "system", "content": str(req.get("system", ""))[:4000]}] + msgs
        out = post_json(base.rstrip("/") + "/chat/completions",
                        {"Authorization": "Bearer " + key, "Content-Type": "application/json"},
                        {"model": model, "messages": msgs,
                         "max_tokens": min(int(req.get("max_tokens", 160)), MAX_TOKENS_CAP)}, timeout=85 if LOCAL_MODEL_URL else 20)
        text = (out.get("choices") or [{}])[0].get("message", {}).get("content") or ""
        self._send(200, {"text": text})

    def _chat(self, req):
        if LOCAL_MODEL_URL:
            return self._chat_openai_compat(req, "local", LOCAL_MODEL_URL, "qwen-local")
        gem = os.environ.get("GEMINI_API_KEY")
        if gem:
            return self._chat_openai_compat(req, gem, "https://generativelanguage.googleapis.com/v1beta/openai",
                                            os.environ.get("LLM_MODEL", "gemini-2.5-flash"))
        if os.environ.get("LLM_API_KEY") and os.environ.get("LLM_BASE_URL"):
            return self._chat_openai_compat(req, os.environ["LLM_API_KEY"], os.environ["LLM_BASE_URL"],
                                            os.environ.get("LLM_MODEL", ""))
        key = os.environ.get("ANTHROPIC_API_KEY")
        if not key:
            return self._send(503, {"error": "no AI key set on the proxy"})
        msgs = [m for m in req.get("messages", []) if m.get("role") in ("user", "assistant")][-6:]
        out = post_json("https://api.anthropic.com/v1/messages",
                        {"x-api-key": key, "anthropic-version": "2023-06-01", "content-type": "application/json"},
                        {"model": MODEL, "max_tokens": min(int(req.get("max_tokens", 160)), MAX_TOKENS_CAP),
                         "system": str(req.get("system", ""))[:4000], "messages": msgs})
        text = "".join(b.get("text", "") for b in out.get("content", []) if b.get("type") == "text")
        self._send(200, {"text": text})

    def _stt(self, wav):
        try:
            from local_stt import transcribe
            self._send(200, {"text": transcribe(wav)})
        except (ImportError, FileNotFoundError):
            self._send(503, {"error": "Local Vosk speech model is not installed"})

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--local-model-url", default="")
    parser.add_argument("--port", type=int, default=PORT)
    args = parser.parse_args()
    LOCAL_MODEL_URL = args.local_model_url.rstrip("/")
    PORT = args.port
    print(f"Blockforge proxy on http://127.0.0.1:{PORT}  model={MODEL}  chat={'on' if (os.environ.get('ANTHROPIC_API_KEY') or os.environ.get('GEMINI_API_KEY') or os.environ.get('LLM_API_KEY')) else 'NO KEY'}")
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
