#!/usr/bin/env python3
"""Gera a tabela de triângulos do Marching Cubes (256 casos) e verifica em grades aleatórias que a
malha é fechada e com orientação consistente. Saída: table.txt (lista por caso, usada em
scripts/presentation/match/voxel_planet.gd). Uso: python3 tools/gen_marching_cubes.py"""
import itertools, random, collections
C=[(0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1)]
E=[(0,1),(1,2),(2,3),(3,0),(4,5),(5,6),(6,7),(7,4),(0,4),(1,5),(2,6),(3,7)]
def edge(a,b):
    for i,(x,y) in enumerate(E):
        if {x,y}=={a,b}: return i
faces=[]
for axis in range(3):
    for val in (0,1):
        cs=[i for i in range(8) if C[i][axis]==val]
        # cyclic order around face
        o=[cs[0]]
        while len(o)<4:
            last=o[-1]
            for c in cs:
                if c not in o and sum(abs(C[c][k]-C[last][k]) for k in range(3))==1:
                    o.append(c);break
        p=[C[i] for i in o]
        u=[p[1][k]-p[0][k] for k in range(3)]; v=[p[2][k]-p[1][k] for k in range(3)]
        n=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
        out=[0,0,0]; out[axis]=1 if val==1 else -1
        if sum(n[k]*out[k] for k in range(3))<0: o.reverse()
        faces.append(o)
table=[]
for case in range(256):
    inside=[(case>>i)&1 for i in range(8)]
    nxt={}
    for f in faces:
        cr=[]  # (pos, edge, kind)
        for i in range(4):
            a,b=f[i],f[(i+1)%4]
            if inside[a]!=inside[b]:
                cr.append((i,edge(a,b),'exit' if inside[a] else 'entry'))
        for j,(i,e,k) in enumerate(cr):
            if k=='entry':
                # next exit forward
                for t in range(1,len(cr)+1):
                    i2,e2,k2=cr[(j+t)%len(cr)]
                    if k2=='exit':
                        nxt[e]=e2;break
    tris=[]
    seen=set()
    for s in list(nxt):
        if s in seen: continue
        loop=[s]; seen.add(s); cur=nxt[s]
        while cur!=s:
            loop.append(cur); seen.add(cur); cur=nxt[cur]
        for i in range(1,len(loop)-1):
            tris.append((loop[0],loop[i],loop[i+1]))
    table.append(tris)
# test watertight + orientation on random fields
def build(field,n):
    tris=[]
    for x,y,z in itertools.product(range(n-1),repeat=3):
        case=0
        for i,c in enumerate(C):
            if field[(x+c[0],y+c[1],z+c[2])]: case|=1<<i
        for t in table[case]:
            vs=[]
            for e in t:
                a,b=E[e]
                pa=(x+C[a][0],y+C[a][1],z+C[a][2]); pb=(x+C[b][0],y+C[b][1],z+C[b][2])
                vs.append(tuple(sorted([pa,pb])))
            tris.append(vs)
    return tris
for trial in range(30):
    n=9; random.seed(trial)
    f={}
    for p in itertools.product(range(n),repeat=3):
        border=min(p)==0 or max(p)==n-1
        f[p]=0 if border else (1 if random.random()<0.5 else 0)
    tris=build(f,n)
    cnt=collections.Counter()
    for t in tris:
        for i in range(3):
            cnt[(t[i],t[(i+1)%3])]+=1
    for (a,b),k in cnt.items():
        assert k==1 and cnt[(b,a)]==1, (trial,a,b,k)
# orientation: single inside corner case 1 -> normal direction
def mid(e):
    a,b=E[e]; return [(C[a][k]+C[b][k])/2 for k in range(3)]
t=table[1][0]; p=[mid(e) for e in t]
u=[p[1][k]-p[0][k] for k in range(3)]; v=[p[2][k]-p[0][k] for k in range(3)]
n=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
print("case1 normal",n,"(corner 0 inside => outward points to +xyz)")
print("max tris",max(len(t) for t in table), "case counts ok", len(table[0]),len(table[255]))
flat=[]
for tris in table:
    flat.append([e for t in tris for e in t])
with open("table.txt","w") as fo:
    fo.write(repr(flat))
