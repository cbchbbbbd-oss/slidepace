"""Draws worlds with the app's own shader (headless Chrome), to look at them before they go into the app.
   render.py ID [seconds ...]   -> /tmp/w-ID.jpg (one row per moment, landscape; add "portrait")"""
import base64, json, os, sys, time
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, '../../SlidePace/Resources/Worlds')


class Stage:
    def __enter__(self):
        self.pw = sync_playwright().start()
        exe = '/usr/bin/google-chrome' if os.path.exists('/usr/bin/google-chrome') else None
        self.b = self.pw.chromium.launch(executable_path=exe, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'])
        self.p = self.b.new_page()
        self.p.goto('file://' + os.path.join(HERE, 'preview.html'))
        self.p.evaluate('s => setup(s)', open(os.path.join(RES, 'world.shader')).read())
        return self

    def __exit__(self, *a):
        self.b.close(); self.pw.stop()

    def load(self, params, img, m1, m2, spr=None):
        def url(f):
            kind = {'jpg': 'jpeg', 'png': 'png', 'webp': 'webp'}[f.rsplit('.', 1)[1]]
            return f'data:image/{kind};base64,' + base64.b64encode(open(f, 'rb').read()).decode()
        return self.p.evaluate('([w,u]) => world(w,u)', [params, {'img': url(img), 'm1': url(m1), 'm2': url(m2), 'spr': url(spr) if spr else None}])

    def draw(self, w, h, t, out, q=0.9):
        d = self.p.evaluate('([w,h,t,q]) => draw(w,h,t,"image/jpeg",q)', [w, h, t, q])
        open(out, 'wb').write(base64.b64decode(d.split(',')[1]))
        return out


DEFAULT = dict(focus=[0.5, 0.5], zoom=1.05, pivot=0.35, move=0.010, growth=1.0, beat=99.0, beatGain=1.0, flowSpeed=0.0, flowPeriod=6.0, ripple=0.0, rippleSize=1.0, horizon=0.5,
               glitter=0.0, sway=0.0, cloth=0.0, twinkle=0.0, twinkleGrid=26.0, twinkleSpeed=1.0, glowWave=1.0, glowGain=0.0, flame=0.0, aurora=0.0, stars=0.0, starScale=34.0, starSky=0.055, curtain=0.0, curtainY=0.45, fog=0.0, fogScale=2.0, fogSpeed=0.02, fogNear=0.2, fogFar=0.9, fogLow=0.0, fogHigh=1.0,
               fogColor=[0.7, 0.75, 0.8], rays=0.0, raysReach=0.7, raysSpeed=0.05, raysFrom=[0.5, 0.0], raysColor=[1.0, 0.95, 0.8], flash=0.0, bolt=0.0, glass=0.0, breathe=0.0,
               breatheAt=[0.5, 0.5], breatheSize=0.1, bob=0.0, wheel=0.0, wheelA=[0.0, 0.0, 0.0], wheelB=[0.0, 0.0, 0.0], wheelC=[0.0, 0.0, 0.0], pixels=0.0, exposure=1.0, contrast=1.0, saturation=1.0, warmth=0.0, vignette=0.35, shade=1.0, soft=0.0,
               kind=0.0, count=0, partSize=1.0, partSpeed=1.0, wind=1.0, partGlow=0.0, partColor=[1.0, 1.0, 1.0], partColor2=[1.0, 1.0, 1.0], partFrom=[0.0, 0.0], partSpread=0.02)
# "also": more things in the air, each a few of the last fields again
