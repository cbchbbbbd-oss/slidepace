"""Checks what the app sent to the Forest stand-in during the UI tests."""
import json, sys

lines = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
print(f"{len(lines)} Forest requests")
signins = [l for l in lines if l["path"] == "/api/v1/sessions"]
assert len(signins) == 1, "expected one wrong password"
gets = [l for l in lines if l["method"] == "GET" and l["path"].startswith("/api/v1/plants")]
assert any("from_date=" in g["path"] for g in gets) and any("from_date=" not in g["path"] for g in gets), gets[:3]
posts = [l for l in lines if l["method"] == "POST" and l["path"] == "/api/v1/plants"]
# signed in through Forest's page: the first send met an expired pass, the second one planted the tree
assert len(posts) == 2 and posts[0]["body"] == posts[1]["body"], f"expected one tree, sent again after renewing, got {len(posts)}"
assert [p["auth"] for p in posts] == ["Bearer pass-1", "Bearer pass-2"], posts
grants = [json.loads(l["body"])["grant_type"] for l in lines if l["path"] == "/oauth/tokens"]
assert grants == ["authorization_code", "refresh_token"], grants
api = [l for l in lines if l["path"].startswith("/api/") and l["path"] != "/api/v1/sessions"]
assert all((l["auth"] or "").startswith("Bearer pass-") or l["cookie"] == "remember_token=mock-token-42" for l in api), api[:3]
assert any(l["path"] == "/api/v1/users/signin" for l in api)
for l in api:
    assert l["origin"] and l["origin"].startswith("chrome-extension://"), l
plant = json.loads(posts[0]["body"])["plant"]
for k in ["start_time", "end_time", "note", "tag", "tree_type_gid", "is_success", "trees"]:
    assert k in plant, f"missing {k}"
assert plant["note"].startswith("[SlidePace] Pathology"), plant["note"]
assert plant["tag"] == 1, plant["tag"]
assert plant["start_time"].endswith("Z") and plant["start_time"] < plant["end_time"]
print("forest check passed:", plant["note"], plant["start_time"], "->", plant["end_time"])
