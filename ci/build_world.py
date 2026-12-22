"""Joins WorldSrc/*.js into the single offline page the app shows behind its screens (SlidePace/Resources/world.html)."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
css = "html,body{margin:0;height:100%;overflow:hidden;background:#000;-webkit-user-select:none}canvas{position:absolute;inset:0;width:100%;height:100%;display:block}#gl{display:none}"
js = "\n".join((root / "WorldSrc" / f).read_text() for f in ["engine.js", "worlds1.js", "worlds2.js", "worlds3.js"])
html = ("<!doctype html><meta charset=utf-8><meta http-equiv=Content-Security-Policy content=\"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'\">"
        "<meta name=viewport content='width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no'>"
        f"<style>{css}</style><canvas id=gl></canvas><canvas id=art></canvas><script>{js}</script>")
(root / "SlidePace/Resources/world.html").write_text(html)
print("world.html", len(html))
