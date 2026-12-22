"""Tiny stand-in for Sanad's webhook: records every POST as one JSON line."""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = int(sys.argv[1])
OUT = sys.argv[2]

# a content pack served for the "new achievements without a new app" test
import os
HERE = os.path.dirname(os.path.abspath(__file__))

# A stand-in for the Google Apps Script "Drive Relay": POST /relay answers with a 302 like Apps Script does,
# and the result is fetched with a GET from /relay-result/<n>. Files live in memory, in relay.json on exit.
RELAY_TOKEN = "relay-test-token"
RELAY_FILES = {}
RELAY_RESULTS = {}
RELAY_LOG = OUT.replace(".jsonl", "") + "-relay.jsonl"

def relay(req):
    if req.get("token") != RELAY_TOKEN:
        return {"ok": False, "error": "unauthorized"}
    action = req.get("action", "save")
    if action == "ping":
        return {"ok": True, "time": "now"}
    if req.get("folder") not in ("SlidePace", "Hermes (1)"):
        return {"ok": False, "error": "folder not allowed"}
    key = req["folder"] + "/" + str(req.get("name", ""))
    if action == "get":
        if key not in RELAY_FILES:
            content_path = os.path.join(HERE, "content", "content.json")
            if req.get("name") == "SlidePace-content.json" and os.path.isfile(content_path):
                return {"ok": True, "content": open(content_path).read()}
            return {"ok": False, "error": "not found"}
        return {"ok": True, "content": RELAY_FILES[key]}
    content = str(req.get("content") or "")
    if not content:
        return {"ok": False, "error": "empty content refused"}
    RELAY_FILES[key] = content
    return {"ok": True, "name": req.get("name"), "size": len(content)}

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/relay-result/"):
            data = json.dumps(RELAY_RESULTS.pop(self.path.rsplit("/", 1)[-1], {"ok": False, "error": "gone"})).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if self.path == "/schedule/today.json":
            # a timetable around today: two lectures yesterday, three today, one tomorrow
            import datetime as dt
            t = dt.date.today()
            rows = [(-1, "08:30", "Pathology", "Cell Injury", "Deniz Aksoy"), (-1, "09:30", "Pharmacology", "Autonomic Drugs", "Selin Kaya"),
                    (0, "08:30", "Medical Pathology", "Hepatitis", "Deniz Aksoy"), (0, "10:30", "Pharmacology", "Laxatives", "Selin Kaya"), (0, "13:30", "Radiology", "Liver Imaging", "Ece Gökçe Polat"),
                    (1, "09:30", "Pathology", "Cirrhosis", "Deniz Aksoy")]
            data = json.dumps({"committee": "MED 304", "exam_date": str(t + dt.timedelta(days=17)), "exam_start": "09:30", "lectures": [
                {"date": str(t + dt.timedelta(days=d)), "start": s, "end": s[:3] + "50", "subject": sub, "title": title, "lecturer": who} for d, s, sub, title, who in rows]}).encode()
            self.send_response(200); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data); return
        name = self.path.rsplit("/", 1)[-1]
        if self.path.startswith("/fixtures/"):
            path = os.path.join(HERE, "..", "SlidePaceTests", "Fixtures", name)
            if not os.path.isfile(path):
                self.send_response(404); self.end_headers(); return
            data = open(path, "rb").read()
            self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data); return
        path = os.path.join(HERE, "content", name)
        if not self.path.startswith("/content/") or not os.path.isfile(path):
            self.send_response(404); self.end_headers(); return
        data = open(path, "rb").read()
        self.send_response(200)
        self.send_header("Content-Type", "application/json" if name.endswith(".json") else "image/png")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(n).decode("utf-8", "replace")
        if self.path == "/relay":
            try:
                req = json.loads(body)
            except Exception:
                req = {}
            result = relay(req)
            with open(RELAY_LOG, "a") as f:
                f.write(json.dumps({"action": req.get("action"), "name": req.get("name"), "ok": result["ok"],
                                    "size": len(str(req.get("content") or ""))}) + "\n")
            rid = str(len(RELAY_RESULTS) + 1) + "-" + str(id(result))
            RELAY_RESULTS[rid] = result
            self.send_response(302)
            self.send_header("Location", "/relay-result/" + rid)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        rec = {"path": self.path, "authorization": self.headers.get("Authorization"),
               "content_type": self.headers.get("Content-Type"), "body": body}
        with open(OUT, "a") as f:
            f.write(json.dumps(rec, ensure_ascii=False) + "\n")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(b'{"ok":true}')

    def log_message(self, *a):
        pass

HTTPServer(("127.0.0.1", PORT), H).serve_forever()
