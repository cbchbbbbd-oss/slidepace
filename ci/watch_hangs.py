"""Watches the app while tests run. When its main thread stays busy, or the test runner waits for it too long,
takes a `sample` of it, so the log shows what the app was doing. Also notes how loaded the whole Mac is."""
import os, re, subprocess, sys, time
out, testlog = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
cpu = open(out + '/cpu.log', 'w', buffering=1)
stamp = lambda: time.strftime('%H:%M:%S', time.gmtime())

def sh(*a, t=20):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout
    except Exception as e: return f'({e})'

def app():
    for l in sh('ps', '-axo', 'pid=,time=,command=').splitlines():
        m = re.match(r'\s*(\d+)\s+(?:(\d+):)?(\d+):([\d.]+)\s+(\S*SlidePace\.app/SlidePace)(\s|$)', l)
        if m: return int(m[1]), int(m[2] or 0) * 3600 + int(m[3]) * 60 + float(m[4])
    return None

taken, running = 0, []
def sample(pid, why):
    """Never waits for `sample` itself: on a loaded Mac it can take minutes."""
    global taken
    if taken >= 24: return
    taken += 1
    f = f'{out}/sample-{taken:02d}-{why}.txt'
    running.append((subprocess.Popen(['sudo', 'sample', str(pid), '1', '5', '-mayDie', '-file', f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL), f, time.time()))
    cpu.write(f'{stamp()} SAMPLE begins {f}\n')

prev, hot, marks, stuck, n = None, 0.0, set(), {}, 0
while True:
    t = time.time(); a = app(); n += 1
    for r in list(running):
        if r[0].poll() is not None:
            running.remove(r); cpu.write(f'{stamp()} SAMPLE done {r[1]} after {t - r[2]:.0f}s\n')
    if a and prev and prev[0] == a[0]:
        load = (a[1] - prev[1]) / max(0.1, t - prev[2])
        hot = hot + (t - prev[2]) if load > 0.85 else 0
        cpu.write(f'{stamp()} pid {a[0]} load {load:.2f} hot {hot:.0f}s mac {os.getloadavg()[0]:.1f}\n')
        if hot == 0: marks = set()
        for m in (12, 30, 55):
            if hot >= m and m not in marks: marks.add(m); sample(a[0], f'hot{m}s')
    else: hot, marks = 0.0, set()
    prev = (a[0], a[1], t) if a else None
    if n % 8 == 0:
        busy = sh('ps', '-Aceo', '%cpu=,rss=,comm=', '-r').splitlines()[:7]
        cpu.write(f'{stamp()} TOP ' + ' | '.join(' '.join(x.split()[:1] + [str(int(x.split()[1]) // 1024) + 'M'] + x.split()[2:]) for x in busy if len(x.split()) > 2) + ' | ' + sh('sysctl', '-n', 'vm.swapusage').strip() + '\n')
    # the runner has been waiting for the app and the log has not moved: blocked rather than busy
    try:
        moved = int(os.path.getmtime(testlog)); quiet = t - moved
        with open(testlog, 'rb') as f:
            f.seek(max(0, os.path.getsize(testlog) - 400)); tail = f.read().decode(errors='replace').rstrip()
        if a and tail.endswith(('mohammedalsaifm4.slidepace to idle', 'accessibility hierarchy for app with pid ' + str(a[0]))):
            for m in (15, 35):
                if quiet > m and m not in stuck.setdefault(moved, set()): stuck[moved].add(m); sample(a[0], f'quiet{m}s')
    except OSError: pass
    time.sleep(2)
