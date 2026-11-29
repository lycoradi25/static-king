# 웹판을 내 컴퓨터에서 열어 보기 (엔진에 필요한 COOP/COEP 머리말을 붙여서 보냄).
# 사용: python tools/serve_web.py build/web 8000   → 브라우저에서 http://localhost:8000
import http.server, sys, os
class H(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()
    def log_message(self, *a): pass
os.chdir(sys.argv[1] if len(sys.argv) > 1 else "build/web")
port = int(sys.argv[2]) if len(sys.argv) > 2 else 8000
print(f"http://localhost:{port}")
http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
