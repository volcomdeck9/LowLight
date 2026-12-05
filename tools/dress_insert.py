import json,re,sys
p='scripts/housing/dressing.gd'
s=open(p).read()
place=json.load(open(sys.argv[1]))
fn={}
for m in re.finditer(r'"(\w+)": return (_\w+)\(\)', s): fn[m.group(1)]=m.group(2)
MARK='\t\t# clutter (5 Dec, measured spots: tools/dress_placer.py)\n'
for hid,lines in place.items():
    f=fn[hid]
    start=s.index('static func %s() -> Array:' % f)
    end=s.index('\n\t]\n', start)
    body=s[start:end]
    if MARK.strip() in body:
        cut=body.index(MARK.rstrip('\n').rstrip())
        body=body[:cut].rstrip('\t')
        body=body.rstrip('\n')
    new=[l for l in lines if not l.startswith('#')]
    body=body.rstrip('\n')+'\n'+MARK+''.join('\t\t'+l+'\n' for l in new)
    body=body.rstrip('\n')
    s=s[:start]+body+s[end:]
open(p,'w').write(s)
