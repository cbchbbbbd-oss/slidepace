"""Checks what the app sent to the Forest stand-in during the UI tests."""
import json, sys

lines = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
print(f"{len(lines)} Forest requests")
signins = [l for l in lines if l["path"] == "/api/v1/sessions"]
assert len(signins) >= 2, "expected a wrong and a right sign-in"
gets = [l for l in lines if l["method"] == "GET" and l["path"].startswith("/api/v1/plants")]
assert any("from_date=" in g["path"] for g in gets) and any("from_date=" not in g["path"] for g in gets), gets[:3]
posts = [l for l in lines if l["method"] == "POST" and l["path"] == "/api/v1/plants"]
assert len(posts) == 1, f"expected exactly one planted tree, got {len(posts)}"
for l in lines:
    if l["path"] != "/api/v1/sessions":
        assert l["cookie"] == "remember_token=mock-token-42", l
    assert l["origin"] and l["origin"].startswith("chrome-extension://"), l
plant = json.loads(posts[0]["body"])["plant"]
for k in ["start_time", "end_time", "note", "tag", "tree_type_gid", "is_success", "trees"]:
    assert k in plant, f"missing {k}"
assert plant["note"].startswith("[SlidePace] Pathology"), plant["note"]
assert plant["tag"] == 1, plant["tag"]
assert plant["start_time"].endswith("Z") and plant["start_time"] < plant["end_time"]
print("forest check passed:", plant["note"], plant["start_time"], "->", plant["end_time"])
