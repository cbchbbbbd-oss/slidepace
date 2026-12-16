import re,glob,sys
keys=set()
pat=re.compile(r'(?:Text|Label|Button|Toggle|TextField|SecureField|LabeledContent|Picker|Lang\.t|Lang\.f|confirmationDialog|DisclosureGroup|Metric\(title:)\(?\s*"((?:[^"\\\n]|\\.)*)"')
pat2=re.compile(r'(?:title|detail|name):\s*"((?:[^"\\\n]|\\.)*)"')
pat3=re.compile(r'\?\s*"((?:[^"\\\n]|\\.)*)"\s*:\s*"((?:[^"\\\n]|\\.)*)"')
pat4=re.compile(r'return\s+"([A-Z][^"]*)"')
for f in glob.glob('SlidePace/**/*.swift',recursive=True):
    s=open(f).read()
    for p in (pat,pat2,pat4):
        for m in p.finditer(s): keys.add(m.group(1))
    for m in pat3.finditer(s): keys.add(m.group(1)); keys.add(m.group(2))
def norm(k):
    # replace interpolations \( ... ) with %@ (handles nested parens)
    out=''; i=0
    while i<len(k):
        if k.startswith('\\(',i):
            depth=0; j=i+1
            while j<len(k):
                if k[j]=='(': depth+=1
                elif k[j]==')':
                    depth-=1
                    if depth==0: break
                j+=1
            out+='%@'; i=j+1
        else: out+=k[i]; i+=1
    return out
keys={norm(k) for k in keys}
ar=open('SlidePace/Resources/ar.lproj/Localizable.strings').read()
have=set(re.findall(r'^"((?:[^"\\\n]|\\.)*)"\s*=',ar,re.M))
skip=set(sys.argv[1:])
missing=sorted(k for k in keys if k not in have and not re.fullmatch(r'[a-z0-9.\-_:/ %@…|]*',k) and k not in skip)
for k in missing: print(repr(k))
print(len(missing),'missing')
