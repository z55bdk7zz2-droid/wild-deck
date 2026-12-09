import re,collections,sys,glob
# usage: python3 agg.py /tmp/sim/res*.txt   -> per-chapter win/death stats for full runs
L=[l for f in sys.argv[1:] for l in open(f).read().splitlines() if l.strip()]
print(f'runs {len(L)}  full-run wins {sum("WIN" in l for l in L)}')
reach=collections.Counter(); 
for l in L:
    ch=1+len(re.findall(r'CLEAR\d',l)); reach[ch]+=1
print('ended in chapter (win counts as 4):',dict(sorted(reach.items())))
for c in '1234':
    st=collections.defaultdict(list);deaths=collections.Counter()
    for l in L:
        segs=re.split(r'CLEAR\d[^|]*',l)
        if len(segs)<int(c): continue
        seg=segs[int(c)-1]
        for m in re.finditer(r'(battle|elite|boss):([\w+]+) (\d+)->(\d+) t(\d+)',seg): st[m[1]].append((int(m[3])-int(m[4]),int(m[5])))
        for m in re.finditer(r'DIED (\w+):([\w+]+) t(\d+) hp0=(\d+)',seg): st[m[1]].append((int(m[4]),int(m[3])));deaths[m[1]]+=1
    print(f'CH{c}:',' '.join(f'{k}: loss {sum(a for a,b in v)/len(v):.0f} t{sum(b for a,b in v)/len(v):.1f} n{len(v)} d{deaths[k]}' for k,v in st.items()))
for l in L:
    for m in re.finditer(r'CLEAR(\d) (\d+)/(\d+) deck=(\d+)',l): pass
cl=collections.defaultdict(list)
for l in L:
    for m in re.finditer(r'CLEAR(\d) (\d+)/(\d+) deck=(\d+)',l): cl[m[1]].append((int(m[2])/int(m[3]),int(m[4])))
for k,v in sorted(cl.items()): print(f'after boss {k}: hp left {100*sum(a for a,b in v)/len(v):.0f}%  deck {sum(b for a,b in v)/len(v):.1f}')
