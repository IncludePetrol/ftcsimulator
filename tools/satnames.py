import sys, re, json
path=sys.argv[1]; out=sys.argv[2]
recs={}
with open(path,'r',errors='replace') as f:
    f.readline(); f.readline()
    buf=''
    for ln,line in enumerate(f):
        if ln>40000: break
        buf+=line.strip()+' '
        if buf.rstrip().endswith('#'):
            m=re.match(r'-(\d+) (\S+) (.*)#',buf.strip())
            if m: recs[int(m.group(1))]=(m.group(2),m.group(3))
            buf=''
bodies=[]
for i in range(993):
    t,rest=recs[i]; assert t=='body',t
    a=int(rest.split()[0][1:])
    info={'i':i}
    seen=0
    while a!=-1 and a in recs and seen<50:
        seen+=1
        typ,r=recs[a]; toks=r.split()
        if typ.startswith('rgb_color'):
            info['rgb']=[float(x) for x in toks[4:7]]
        elif typ.startswith('string_attrib'):
            # $next $prev $owner $x keep keep_kept ignore len key len value
            s=r.split(' ignore ',1)[1] if ' ignore ' in r else ''
            m=re.match(r'(\d+) (.*)',s)
            if m:
                n=int(m.group(1)); key=m.group(2)[:n]; rem=m.group(2)[n:].strip()
                m2=re.match(r'(\d+) (.*)',rem)
                val=m2.group(2)[:int(m2.group(1))] if m2 else rem
                info[key]=val
        a=int(toks[1][1:])
    bodies.append(info)
json.dump(bodies,open(out,'w'),indent=0)
from collections import Counter
c=Counter(b.get('ATTRIB_XSTEP_PRODUCT_ID','?') for b in bodies)
for k,v in c.most_common(80): print(v,k)
