"""Splits the checks over several Macs, so a full one takes under an hour.

  shards.py plan "<commit message>"   the shards this push needs, as JSON
  shards.py left "<plan json>"        those that have not published their results yet (stdin: git ls-remote output)
"""
import json, re, sys

UI = "SlidePaceUITests/"
FULL = [
    {"name": "app", "tests": "SlidePaceTests " + UI + "ScreenshotTests", "shots": True, "ipa": True, "traffic": ""},
    {"name": "flows", "tests": UI + "FlowUITests", "shots": False, "ipa": False, "traffic": "webhook"},
    {"name": "plans", "tests": UI + "ScheduleUITests " + UI + "PlanUITests", "shots": False, "ipa": False, "traffic": ""},
    {"name": "extras", "tests": UI + "FeatureUITests " + UI + "CountdownUITests", "shots": False, "ipa": False, "traffic": "forest"},
]


def plan(message):
    only = re.search(r"\[only:([^\]]*)\]", message)
    if not only:
        return FULL
    return [{"name": "app", "tests": only[1].strip(), "shots": False, "ipa": True, "traffic": ""}]


if __name__ == "__main__":
    if sys.argv[1] == "plan":
        print(json.dumps(plan(sys.argv[2])))
    else:
        refs = sys.stdin.read()
        print(json.dumps([s for s in json.loads(sys.argv[2]) if not re.search(r"/ci-logs/slidepace-\d+-" + s["name"] + r"$", refs, re.M)]))
