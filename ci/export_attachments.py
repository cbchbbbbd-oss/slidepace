"""Copies screenshots and images out of an .xcresult with readable names."""
import json, os, shutil, subprocess, sys

result, out = sys.argv[1], sys.argv[2]
raw = out + "/_raw"
os.makedirs(raw, exist_ok=True)
subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", result, "--output-path", raw], check=True)
manifest = json.load(open(os.path.join(raw, "manifest.json")))
n = 0
for test in manifest:
    for a in test.get("attachments", []):
        src = os.path.join(raw, a["exportedFileName"])
        name = a.get("suggestedHumanReadableName") or a["exportedFileName"]
        # suggested names look like "en-01-home_0_<uuid>.png"; keep the readable part
        base, ext = os.path.splitext(name)
        base = base.split("_0_")[0]
        dst = os.path.join(out, base + ext)
        i = 2
        while os.path.exists(dst):
            dst = os.path.join(out, f"{base}-{i}{ext}"); i += 1
        shutil.copy(src, dst)
        n += 1
shutil.rmtree(raw)
print(f"exported {n} attachments to {out}")
