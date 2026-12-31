"""Splits the checks over several Macs, so a full one takes under an hour.

  shards.py "<commit message>"   the shards this push needs, as JSON
  [only:…] these tests alone, [shards:…] these parts, [on:…] this kind of Mac, [noipa] without the app file
"""
import json, re, sys

UI = "SlidePaceUITests/"
FULL = [
    {"name": "app", "tests": "SlidePaceTests " + UI + "ScreenshotTests", "shots": True, "ipa": True, "traffic": ""},
    {"name": "flows", "tests": UI + "FlowUITests", "shots": False, "ipa": False, "traffic": "webhook"},
    {"name": "plans", "tests": UI + "ScheduleUITests " + UI + "PlanUITests " + UI + "RoadUITests", "shots": False, "ipa": False, "traffic": ""},
    {"name": "extras", "tests": UI + "FeatureUITests " + UI + "CountdownUITests " + UI + "RoundsUITests " + UI + "OutsideUITests", "shots": False, "ipa": False, "traffic": "forest"},
    {"name": "library", "tests": UI + "SittingUITests " + UI + "LibraryUITests " + UI + "StudyUITests", "shots": False, "ipa": False, "traffic": ""},
    {"name": "kingdom", "tests": UI + "RealmUITests", "shots": False, "ipa": False, "traffic": ""},
]


def plan(message):
    on = re.search(r"\[on:([^\]]*)\]", message)
    for s in FULL:
        s["runner"] = on[1].strip() if on else "macos-15"
    only = re.search(r"\[only:([^\]]*)\]", message)
    if only:
        return [{"name": "app", "tests": only[1].strip(), "shots": False, "ipa": "[noipa]" not in message, "traffic": "", "runner": FULL[0]["runner"]}]
    some = re.search(r"\[shards:([^\]]*)\]", message)
    return [s for s in FULL if not some or s["name"] in some[1].split()]


if __name__ == "__main__":
    print(json.dumps(plan(sys.argv[1])))
