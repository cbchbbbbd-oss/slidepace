"""Watches the app while tests run. When its main thread stays busy (or the test runner waits for it too long),
takes a `sample` of it, so the log shows what the app was doing."""
import os, re, subprocess, sys, time
out, testlog = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
cpu = open(out + '/cpu.log', 'w', buffering=1)

def sh(*a):
    return subprocess.run(a, capture_output=True, text=True).stdout

def app():
    for l in sh('ps', '-axo', 'pid=,time=,command=').splitlines():
        m = re.match(r'\s*(\d+)\s+(?:(\d+):)?(\d+):([\d.]+)\s+(\S*SlidePace\.app/SlidePace)(\s|$)', l)
        if m: return int(m[1]), int(m[2] or 0) * 3600 + int(m[3]) * 60 + float(m[4])
    return None

taken = 0
def sample(pid, why):
    global taken
    if taken >= 24: return
    taken += 1
    f = f'{out}/sample-{taken:02d}-{why}.txt'
    subprocess.run(['sudo', 'sample', str(pid), '2', '5', '-mayDie', '-file', f], capture_output=True)
    cpu.write(f'{time.strftime("%H:%M:%S")} SAMPLE {f}\n')

prev, hot, marks, stuck = None, 0.0, set(), set()
while True:
    t = time.time(); a = app()
    if a and prev and prev[0] == a[0]:
        load = (a[1] - prev[1]) / max(0.1, t - prev[2])
        hot = hot + (t - prev[2]) if load > 0.85 else 0
        cpu.write(f'{time.strftime("%H:%M:%S")} pid {a[0]} load {load:.2f} hot {hot:.0f}s\n')
        if hot == 0: marks = set()
        for m in (12, 30, 55):
            if hot >= m and m not in marks: marks.add(m); sample(a[0], f'hot{m}s')
    else: hot, marks = 0.0, set()
    prev = (a[0], a[1], t) if a else None
    # the runner has been waiting for the app and the log has not moved: blocked rather than busy
    try:
        quiet = t - os.path.getmtime(testlog)
        with open(testlog, 'rb') as f:
            f.seek(max(0, os.path.getsize(testlog) - 400)); tail = f.read().decode(errors='replace')
        if a and 25 < quiet < 58 and tail.rstrip().endswith('to idle') and int(os.path.getmtime(testlog)) not in stuck and hot < 12:
            stuck.add(int(os.path.getmtime(testlog))); sample(a[0], 'quiet')
    except OSError: pass
    time.sleep(2)
