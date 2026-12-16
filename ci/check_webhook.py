"""Checks what the app delivered to the test webhook during the UI tests."""
import json, sys

lines = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
print(f"{len(lines)} webhook calls")
assert lines, "the app never called the webhook"
kinds = []
for rec in lines:
    assert rec["path"] == "/hook", rec["path"]
    assert rec["authorization"] == "Bearer s3cr3t", rec["authorization"]
    assert rec["content_type"] == "application/json", rec["content_type"]
    p = json.loads(rec["body"])
    assert p["app"] == "SlidePace" and p["schema"] == 2
    kinds.append(p["kind"])
    for s in p["sessions"]:
        for k in ["subject", "file", "started_at", "ended_at", "active_minutes", "slides", "avg_seconds_per_slide",
                  "target_seconds_per_slide", "slides_over_target", "laps_seconds", "recovered"]:
            assert k in s, f"missing {k}"
        assert s["subject"] == "Biochemistry", s["subject"]
        assert s["target_seconds_per_slide"] == 15
        assert s["slides"] >= 1
    print(p["kind"], "|", p["summary_ar"])
assert kinds[0] == "test", kinds
assert kinds.count("sessions") >= 2, f"expected the manual send and the automatic send, got {kinds}"
print("webhook check passed:", kinds)
