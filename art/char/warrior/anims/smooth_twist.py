# Spreads the forearm twist (roll about the bone axis) of each Warrior combo hit over its windup+strike+recover
# timeline, so no frame turns the forearm 90-164 deg at once (the "wrist jump"). Swing kept; first/last pose pinned.
# Run from the repo root on the ORIGINAL clips: python3 art/char/warrior/anims/smooth_twist.py RightLowerArm 0.033
import re,sys,math,numpy as np
from scipy.spatial.transform import Rotation as Rot
from scipy.ndimage import gaussian_filter1d
KFS='art/char/warrior/anims/kfs/'
BONE=sys.argv[1] if len(sys.argv)>1 else 'RightLowerArm'
SIGMA_S=float(sys.argv[2]) if len(sys.argv)>2 else 0.05
CF=re.compile(r'(<string name="Name">'+BONE+r'</string><CoordinateFrame name="CFrame">)(.*?)(</CoordinateFrame>)')
def rd(body):
    v={m.group(1):float(m.group(2)) for m in re.finditer(r'<(\w+)>([^<]*)</\1>',body)}
    return v,np.array([[v[f'R{i}{j}'] for j in range(3)] for i in range(3)])
def wr(v,R):
    s=''.join(f'<{a}>{v[a]:g}</{a}>' for a in 'XYZ')
    s+=''.join(f'<R{i}{j}>{R[i][j]:.6g}</R{i}{j}>' for i in range(3) for j in range(3));return s
def twist(R):
    x,y,z,w=Rot.from_matrix(R).as_quat()
    return 2*math.atan2(y,w)
def ytw(a): return Rot.from_rotvec([0,a,0]).as_matrix()
for h in (1,2,3):
    files=[f'Warrior_Combo3_Hit{h}_{p}.rbxmx' for p in ('Windup','Strike','Recover')]
    texts=[open(KFS+f,encoding='utf-8').read() for f in files]
    # timeline: keyframes in order (times strictly increasing in file? sort by time)
    seq=[]; off=0
    for fi,t in enumerate(texts):
        ks=[]
        for m in re.finditer(r'<float name="Time">([^<]*)</float>',t):
            tm=float(m.group(1)); c=CF.search(t,m.end())
            ks.append((tm,c.start(2)))
        ks.sort()
        for tm,pos in ks: seq.append((off+tm,fi,pos))
        off+=ks[-1][0]
    # dedupe boundary (last of clip i equals first of clip i+1 at same time): keep both
    T=np.array([s[0] for s in seq])
    mats=[];vals=[]
    for tm,fi,pos in seq:
        body=texts[fi][pos:texts[fi].index('</CoordinateFrame>',pos)]
        v,R=rd(body);vals.append(v);mats.append(R)
    tw=np.unwrap([twist(R) for R in mats])
    # sample uniformly at 1/60 for gaussian, then back
    grid=np.arange(0,T[-1]+1e-9,1/60); g=np.interp(grid,T,tw)
    gs=gaussian_filter1d(g,SIGMA_S*60,mode='nearest')
    # pin ends: blend correction to zero at both ends so combo joins keep the original pose
    corr=gs-g; ramp=np.clip(np.minimum(grid,T[-1]-grid)/0.05,0,1); gs=g+corr*ramp
    new=np.interp(T,grid,gs)
    out=[list(t) for t in texts]
    edits={}
    for k,(tm,fi,pos) in enumerate(seq):
        R=mats[k]; R2=R@ytw(new[k]-tw[k])  # local-Y twist change, swing kept
        body_end=texts[fi].index('</CoordinateFrame>',pos)
        edits.setdefault(fi,[]).append((pos,body_end,wr(vals[k],R2)))
    for fi,es in edits.items():
        t=texts[fi]
        for a,b,s in sorted(es,reverse=True): t=t[:a]+s+t[b:]
        open(KFS+files[fi],'w',encoding='utf-8',newline='').write(t)
    d=np.abs(np.diff(new)); print(f'Hit{h}: max twist step before {np.max(np.abs(np.diff(tw)))*57.3:.0f} deg, after {d.max()*57.3:.0f} deg')
