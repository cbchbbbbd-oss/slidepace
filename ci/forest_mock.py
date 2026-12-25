"""Stand-in for Forest's server during UI tests: 3 years of plants, sign-in, tags, planting. Logs every request."""
import hashlib, html, json, random, sys
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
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
                           "is_success": rng.random() > 0.05, "user_id": 7,
                           "trees": [{"id": pid * 10 + k, "tree_type": 114, "is_dead": False, "phase": 4} for k in range(max(1, mins // 30))]})   # long sessions grow several trees
            pid += 1
PLANTED = []
CHALLENGES = {}   # one-time codes and the challenge each was made for
PASSES = set()    # access passes that are valid now

class H(BaseHTTPRequestHandler):
    def log(self, body=""):
        with open(LOG, "a") as f:
            f.write(json.dumps({"method": self.command, "path": self.path, "cookie": self.headers.get("Cookie"), "auth": self.headers.get("Authorization"),
                                "origin": self.headers.get("Origin"), "body": body}) + "\n")

    def send(self, code, obj):
        data = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def authed(self):
        return self.headers.get("Cookie") == f"remember_token={TOKEN}" or (self.headers.get("Authorization") or "")[7:] in PASSES

    def entry(self, u):
        """Forest's sign-in page: Apple goes through another page first, like the real one."""
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        need = {"response_type": "code", "code_challenge_method": "S256", "audience": "seekrtech.forest", "scope": "/", "platform": "web"}
        ok = all(q.get(k) == v for k, v in need.items()) and len(q.get("code_challenge", "")) == 64
        origin = f"http://127.0.0.1:{PORT}"
        if u.path == "/entry":
            body = f"<h1>{'Forest' if ok else 'BAD REQUEST'}</h1><p><a href='/apple?{html.escape(u.query)}'>Continue with Apple</a></p><p><a href='{q.get('redirect_uri')}?error=denied'>No thanks</a></p>"
        else:
            code = f"code-{len(CHALLENGES)}"
            CHALLENGES[code] = q["code_challenge"]
            body = f"<h1>Apple</h1><p><a href='{q['redirect_uri']}?code={code}&origin={origin}'>Use Face ID</a></p>"
        data = f"<!doctype html><meta name=viewport content='width=device-width'><body style='font:28px sans-serif;padding:40px'>{body}".encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        self.log()
        u = urlparse(self.path)
        if u.path in ("/entry", "/apple"):
            return self.entry(u)
        if not self.authed():
            return self.send(401, {"error": "unauthorized"})
        if u.path == "/api/v1/tags":
            return self.send(200, {"tags": TAGS})
        if u.path == "/api/v1/users/7":
            everything = PLANTS + PLANTED
            trees = {ok: sum(len(p.get("trees") or [1]) for p in everything if bool(p["is_success"]) == ok) for ok in (True, False)}
            at = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
            minutes = int(sum((at(p["end_time"]) - at(p["start_time"])).total_seconds() for p in everything) // 60)
            return self.send(200, {"id": 7, "health_tree_count": trees[True], "dead_tree_count": trees[False], "total_minutes": minutes})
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
        if u.path == "/oauth/tokens":
            b = json.loads(body)
            if b.get("grant_type") == "authorization_code":
                want = CHALLENGES.pop(b.get("code"), None)
                if want is None or hashlib.sha256(b.get("code_verifier", "").encode()).hexdigest() != want:
                    return self.send(400, {"error": "invalid_grant"})
                PASSES.add("pass-1")
                return self.send(200, {"access_token": "pass-1", "refresh_token": "renew-1"})
            if b.get("refresh_token") == "renew-1":
                PASSES.add("pass-2")
                return self.send(200, {"access_token": "pass-2"})
            return self.send(403, {"error": "invalid_grant"})
        if not self.authed():
            return self.send(401, {"error": "unauthorized"})
        if u.path == "/api/v1/users/signin":
            return self.send(200, {"id": 7, "name": "Me", "email": "me@example.com"})
        if u.path == "/api/v1/plants":
            PASSES.discard("pass-1")   # the first pass runs out here: the app must renew it and send the tree again
            if not self.authed():
                return self.send(401, {"error": "expired"})
            p = json.loads(body)["plant"]
            new = dict(p, id=100000 + len(PLANTED), user_id=7)
            PLANTED.append(new)
            return self.send(201, new)
        self.send(404, {})

    def log_message(self, *a):
        pass

print(f"{len(PLANTS)} plants", flush=True)
ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
