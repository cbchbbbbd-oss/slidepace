"""Lists English texts in the app that have no Arabic translation yet."""
import re, glob, sys
have = set(re.findall(r'^"((?:[^"\\]|\\.)*)"\s*=', open('SlidePace/Resources/ar.lproj/Localizable.strings').read(), re.M))
lit = r'"((?:[^"\\]|\\.)*)"'
pats = [r'\b(?:Text|Label|Toggle|Button|Section|LabeledContent|Picker|Stepper|TextField|SecureField|DisclosureGroup|DatePicker|Metric|PanelTitle|ControlButton|ShareLink|PhotosPicker|NavigationLink)\(\s*(?:title:\s*)?' + lit,
        r'Lang\.[tf]\(\s*' + lit, r'\btitle:\s*' + lit, r'\bdetail:\s*' + lit, r'\bname:\s*' + lit + r',\s*world:', r'\bworld:\s*' + lit, r'return ' + lit, r'\?\s*' + lit + r'\s*:\s*' + lit, r'key:\s*' + lit,
        r'\b(?:tool|link)\("[^"]*",\s*' + lit, r'\bfact\([^"]*(?:"[^"]*"[^"]*)?,\s*' + lit,
        r'\bf\("[a-z0-9-]+",\s*' + lit + r',\s*' + lit, r'"home-\d+",\s*' + lit]
found = {}
for f in glob.glob('SlidePace/**/*.swift', recursive=True):
    s = open(f).read()
    for p in pats:
        for m in re.finditer(p, s):
            for k in m.groups():
                if k and re.search(r'[A-Za-z]{3}', k) and ' ' in k or (k and k[:1].isupper() and k.isalpha()): found.setdefault(k, f)
out = []
for k, f in sorted(found.items(), key=lambda x: x[1]):
    key = re.sub(r'\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)', '%@', k)
    if key not in have and k not in have: out.append((f.split('/')[-1], key))
for f, k in out: print(f'{f}: {k}')

# phrases with forms in braces ("%@ {يوم|يومين|أيام|يوم}") only work through Lang.f
arabic = dict(re.findall(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', open('SlidePace/Resources/ar.lproj/Localizable.strings').read(), re.M))
forms = {k for k, v in arabic.items() if '{' in v}
bad = []
for k in forms:
    for body in re.findall(r'\{([^{}]*)\}', arabic[k]):
        if body.count('|') != 3: bad.append(f'{k}: needs four forms, has {{{body}}}')
    if k.count('%@') != arabic[k].count('%@'): bad.append(f'{k}: number of %@')
for f in glob.glob('SlidePace/**/*.swift', recursive=True):
    s = open(f).read()
    for m in re.finditer(lit, s):
        key = re.sub(r'\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)', '%@', m[1])
        if key in forms and not s[:m.start()].rstrip().endswith('Lang.f(') and not f.endswith('Lang.swift'): bad.append(f'{f}: "{m[1]}" must go through Lang.f')
for b in bad: print('FORMS', b)
sys.exit(1 if bad else 0)
