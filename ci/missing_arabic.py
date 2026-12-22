"""Lists English texts in the app that have no Arabic translation yet."""
import re, glob, sys
have = set(re.findall(r'^"((?:[^"\\]|\\.)*)"\s*=', open('SlidePace/Resources/ar.lproj/Localizable.strings').read(), re.M))
lit = r'"((?:[^"\\]|\\.)*)"'
pats = [r'\b(?:Text|Label|Toggle|Button|Section|LabeledContent|Picker|Stepper|TextField|SecureField|DisclosureGroup|DatePicker|Metric|PanelTitle|ControlButton|ShareLink|PhotosPicker|NavigationLink)\(\s*(?:title:\s*)?' + lit,
        r'Lang\.[tf]\(\s*' + lit, r'\btitle:\s*' + lit, r'\bdetail:\s*' + lit, r'\bname:\s*' + lit + r',\s*world:', r'\bworld:\s*' + lit, r'return ' + lit, r'\?\s*' + lit + r'\s*:\s*' + lit, r'key:\s*' + lit,
        r'\b(?:tool|link)\("[^"]*",\s*' + lit, r'\bfact\([^"]*(?:"[^"]*"[^"]*)?,\s*' + lit]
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
sys.exit(0)
