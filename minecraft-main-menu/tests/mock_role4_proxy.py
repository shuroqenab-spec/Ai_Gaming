"""Mock HTTP server for local automated testing; this is not a real model."""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.path != "/chat" or not payload.get("messages") or not payload.get("system"):
            self.send_error(400)
            return
        body = json.dumps({"text": json.dumps({"say": "Build a shelter.", "select": "Oak Planks"})}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 18787), Handler).serve_forever()
