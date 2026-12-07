import re,collections,sys
for c in '1234':
    L=open(f'/tmp/sim/res{c}.txt').read().splitlines()
    wins=sum(1 for l in L if 'CLEAR' in l or 'WIN' in l)
    st=collections.defaultdict(list); deaths=collections.Counter()
    for l in L:
        for m in re.finditer(r'(battle|elite|boss):([\w+]+) (\d+)->(\d+) t(\d+)',l):
            st[m[1]].append((int(m[3])-int(m[4]),int(m[5])))
        for m in re.finditer(r'DIED (\w+):([\w+]+) t(\d+) hp0=(\d+)',l):
            st[m[1]].append((int(m[4]),int(m[3])));deaths[m[1]]+=1
    print(f'CH{c}: bot wins {wins}/{len(L)}', ' '.join(f'{k}: avgLoss {sum(a for a,b in v)/len(v):.0f} turns {sum(b for a,b in v)/len(v):.1f} n{len(v)} deaths{deaths[k]}' for k,v in st.items()))
