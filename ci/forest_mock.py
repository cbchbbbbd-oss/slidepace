"""Stand-in for Forest's server during UI tests: 3 years of plants, sign-in, tags, planting. Logs every request."""
import json, random, sys
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlparse, parse_qs

PORT = int(sys.argv[1])
LOG = sys.argv[2]
TOKEN = "mock-token-42"
TAGS = [{"tag_id": 1, "title": "Pathology", "deleted": False}, {"tag_id": 2, "title": "Pharmacology", "deleted": False},
        {"tag_id": 3, "title": "Anatomy", "deleted": False}, {"tag_id": 9, "title": "Old", "deleted": True}]

rng = random.Random(7)
now = datetime.now(timezone.utc)
PLANTS = []
pid = 1
for d in range(0, 3 * 365):
    if rng.random() < 0.45:
        for _ in range(rng.randint(1, 3)):
            start = (now - timedelta(days=d + 2)).replace(hour=rng.randint(7, 21), minute=rng.randint(0, 59), second=0, microsecond=0)
            mins = rng.choice([25, 30, 45, 60, 90, 120])
            PLANTS.append({"id": pid, "start_time": start.isoformat(timespec="milliseconds").replace("+00:00", "Z"),
                           "end_time": (start + timedelta(minutes=mins)).isoformat(timespec="milliseconds").replace("+00:00", "Z"),
                           "tag": rng.choice([1, 1, 2, 3, 0]), "note": rng.choice(["", "Lecture", "Revision"]),
                           "is_success": rng.random() > 0.05, "user_id": 7})
            pid += 1
PLANTED = []

class H(BaseHTTPRequestHandler):
    def log(self, body=""):
        with open(LOG, "a") as f:
            f.write(json.dumps({"method": self.command, "path": self.path, "cookie": self.headers.get("Cookie"),
                                "origin": self.headers.get("Origin"), "body": body}) + "\n")

    def send(self, code, obj):
        data = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def authed(self):
        return self.headers.get("Cookie") == f"remember_token={TOKEN}"

    def do_GET(self):
        self.log()
        u = urlparse(self.path)
        if not self.authed():
            return self.send(401, {"error": "unauthorized"})
        if u.path == "/api/v1/tags":
            return self.send(200, {"tags": TAGS})
        if u.path == "/api/v1/users/7":
            alive = [p for p in PLANTS + PLANTED if p["is_success"]]
            return self.send(200, {"id": 7, "health_tree_count": len(alive), "dead_tree_count": len(PLANTS) + len(PLANTED) - len(alive), "total_minutes": 0})
        if u.path == "/api/v1/plants":
            q = parse_qs(u.query)
            since = q.get("from_date", ["1970-01-01T00:00:00.000Z"])[0]
            since_dt = datetime.fromisoformat(since.replace("Z", "+00:00"))
            out = [p for p in PLANTS + PLANTED if datetime.fromisoformat(p["start_time"].replace("Z", "+00:00")) >= since_dt]
            return self.send(200, out)
        self.send(404, {})

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(n).decode()
        self.log(body)
        u = urlparse(self.path)
        if u.path == "/api/v1/sessions":
            s = json.loads(body or "{}").get("session", {})
            if s.get("email") == "me@example.com" and s.get("password") == "pw":
                return self.send(200, {"remember_token": TOKEN, "user_id": 7})
            return self.send(403, {"error": "wrong"})
        if not self.authed():
            return self.send(401, {"error": "unauthorized"})
        if u.path == "/api/v1/plants":
            p = json.loads(body)["plant"]
            new = dict(p, id=100000 + len(PLANTED), user_id=7)
            PLANTED.append(new)
            return self.send(201, new)
        self.send(404, {})

    def log_message(self, *a):
        pass

print(f"{len(PLANTS)} plants", flush=True)
HTTPServer(("127.0.0.1", PORT), H).serve_forever()
