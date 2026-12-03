import numpy as np, subprocess, json, pyloudnorm as pyln, sys, os
SR=44100; SRC='/home/user/Legends-ON/art/audio/tank/'
def load(n,d=SRC):
    raw=subprocess.run(['ffmpeg','-v','quiet','-i',d+n+'.mp3','-f','f32le','-ac','1','-ar',str(SR),'-'],capture_output=True).stdout
    return np.frombuffer(raw,np.float32).copy()
NAMES=[f[:-4] for f in os.listdir(SRC) if f.endswith('.mp3')]
CL={n:load(n) for n in NAMES}
V2='/mnt/user-data/uploads/Orel claude/tank-sfx/v2/'
for f in os.listdir(V2):
    if f.endswith('.mp3'): CL['n_'+f[:-4]]=load(f[:-4],V2)
def peak_t(x):
    e=np.convolve(np.abs(x),np.ones(441)/441,'same'); return int(np.argmax(e))/SR
KD='/tmp/claude-0/tank3d/kenney/snd/'
for f in os.listdir(KD):
    if f.endswith('.mp3'): CL['k_'+f[:-4]]=load(f[:-4],KD)
def rs(x,rate):
    if abs(rate-1)<1e-3: return x
    n=int(len(x)/rate); return np.interp(np.arange(n)*rate,np.arange(len(x)),x).astype(np.float32)
def thump(f0=70,f1=32,d=.45):
    t=np.arange(int(d*SR))/SR; f=f1+(f0-f1)*np.exp(-t*9); ph=2*np.pi*np.cumsum(f)/SR
    return (np.sin(ph)*np.exp(-t*7)*(1-np.exp(-t*400))).astype(np.float32)
def click(d=.03):
    t=np.arange(int(d*SR))/SR; n=np.random.default_rng(1).standard_normal(len(t))
    return (n*np.exp(-t*160)).astype(np.float32)
def sizzle(d=1.2,seed=0):
    rng=np.random.default_rng(seed); t=np.arange(int(d*SR))/SR; n=rng.standard_normal(len(t))
    hp=n-np.convolve(n,np.ones(6)/6,'same')  # crude high-pass
    crack=(rng.random(len(t))>.9993)*rng.standard_normal(len(t))*4
    return ((hp*.5+crack)*np.exp(-t*2.6)*(1-np.exp(-t*30))).astype(np.float32)
def ring(f=660,d=1.6):
    t=np.arange(int(d*SR))/SR; y=sum(a*np.sin(2*np.pi*f*m*t)*np.exp(-t*(2+m*1.4)) for m,a in [(1,1),(2.76,.5),(5.4,.25),(8.9,.12)])
    return (y*(1-np.exp(-t*800))).astype(np.float32)
def suck(d=.5):  # reversed swell into the hit
    x=CL['acc_void'][:int(d*SR)]; x=x[::-1].copy(); return x*np.linspace(.2,1,len(x))**2
STYLE={
 'A':lambda t,g:[('acc_molten',t,.55*g,1),(sizzle(1.3,int(t*100)),t+.02,.35*g,1)],
 'B':lambda t,g:[(suck(.45),t-.45,.6*g,1),('acc_void',t,.5*g,1),(thump(55,24,.7),t,.8*g,1)],
 'C':lambda t,g:[('acc_rune',t,.55*g,1),(ring(740,1.5),t+.01,.22*g,1),(ring(1110,1.1),t+.09,.12*g,1)],
}
def HIT(t,g,st,heavy=False):
    K=[('k_impact_punch_heavy_001',t,.7*g,.55),('k_impact_mining_000',t,.6*g,.6),('k_impact_plate_heavy_000',t+.01,.45*g,.55)] if heavy else [('k_impact_punch_heavy_000',t,.6*g,.75),('k_impact_metal_heavy_000',t,.45*g,.7)]
    L=K+[(click(),t,.5*g,1),(thump(80 if heavy else 95,30,.5 if heavy else .3),t,(.9 if heavy else .55)*g,1)]
    return L+STYLE[st](t,g if heavy else g*.6)
def S(n,t,g=1,r=1): return [(n,t,g,r)]
MOVES={
 'TN1':(2.7,lambda st:S('rod_swing',.12,.8,1.1)+S('rod_hit',.25,.8)+HIT(.25,.5,st)+S('rod_swing',.5,.8,1.15)+S('rod_hit',.62,.8,1.05)+HIT(.62,.5,st)+S('rod_swing',1.08,1,.9)+S('finisher_slam',1.24,1)+HIT(1.25,1,st,True)),
 'TN2':(2.8,lambda st:S('guard_raise',0,.9)+S('block',.69,1)+[('k_impact_metal_heavy_000',.69,.6,.75)]+[(ring(520,1.2),.69,.25,1)]+STYLE[st](.7,.5)+S('block',1.69,1,.96)+[('k_impact_metal_heavy_002',1.69,.6,.8)]+[(ring(500,1.2),1.69,.25,1)]+STYLE[st](1.7,.5)),
 'TN3':(2.9,lambda st:S('parry_whip',.53,1)+[('k_impact_bell_heavy_000',.53,.45,.8),('k_chop',.53,.4,.8)]+[(ring(1320,1.4),.53,.35,1),(click(),.53,.7,1)]+STYLE[st](.56,.8)+(S('chain_throw',.53,.4) if st=='A' else [])+S('stun',.85,.55)),
 'TN4':(3.6,lambda st:S('charge_rumble',.1,.9)+S('rod_swing',1.34,.8,.85)+S('earth_slam',1.42,1)+HIT(1.43,1.1,st,True)),
 'TN5':(4.2,lambda st:S('rod_swing',.28,.6,1.2)+S('chain_throw',.33,.9)+[('k_impact_metal_light_000',.36+i*.04,.18,1.4+i*.08) for i in range(5)]+S('chain_latch',.55,1)+STYLE[st](.56,.45)+S('chain_pull',.68,.9)+S('body_throw',2.15,.9)+S('body_impact',2.75,1)+HIT(2.76,.9,st,True)),
 'TN6':(2.6,lambda st:S('earth_slam',.38,.8,1.25)+S('rod_hit',.4,.5,.7)+HIT(.42,.9,st,True)),
 'TN7':(3.2,lambda st:S('guard_raise',.1,.9,.8)+S('earth_slam',.25,.55,1.15)+STYLE[st](.3,.6)+S('block',1.55,.8,.85)+STYLE[st](1.57,.4)+S('block',2.25,.8,.8)+STYLE[st](2.27,.4)),
 'TN8':(3.8,lambda st:S('rod_swing',.45,.6,.8)+S('titan_spin',.55,1)+[('k_cloth_1',.6+i*.17,.4,.7+i*.05) for i in range(4)]+sum([S('rod_swing',.62+i*.17,.55,1.05+.06*(i%2))+S('rod_hit',.7+i*.17,.35,1.1-.05*(i%2)) for i in range(4)],[])+S('finisher_slam',1.33,.9)+S('earth_slam',1.36,.9,.95)+HIT(1.38,1.1,st,True)),
}
KEY={'TN1':(1.25,1.25),'TN2':(.69,.69),'TN3':(.53,.53),'TN4':(1.42,1.42),'TN5':(.55,2.76),'TN6':(.42,.42),'TN7':(.27,.27),'TN8':(1.38,1.38)}
def NEW(mid,st):
    kb,ks=KEY[mid]; b='n_body_'+mid; g='n_sig_'+mid+'-'+st
    return [(b,max(0,kb-peak_t(CL[b])),1.0,1),(g,max(0,ks-peak_t(CL[g])),1.0,1)]
# depth pass (free edits of existing clips only): a sub drop under every big hit, a low crunch layer, and a short duck just before contact
HITS={'TN1':[(.27,0),(.64,0),(1.27,1)],'TN2':[(.69,0),(1.69,0)],'TN3':[(.53,1)],'TN4':[(1.42,1)],'TN5':[(.55,0),(2.76,1)],'TN6':[(.42,1)],'TN7':[(.27,1),(1.55,0),(2.25,0)],'TN8':[(1.38,1)]}
def DEPTH(mid):
    L=[]
    for h,b in HITS[mid]:
        if b: L+=[(thump(52,22,.9),h,.75,1),('k_chop',h,.55,.62),('k_impact_mining_000',h+.005,.45,.42),('k_impact_glass_heavy_000',h+.01,.16,.5),(click(.02),h,.6,1)]
        else: L+=[('k_chop',h,.42,.9),(click(.015),h,.45,1),(thump(110,45,.16),h,.4,1)]
    return L
def duck(out,mid):
    env=np.ones(len(out),np.float32)
    for h,b in HITS[mid]:
        i1=int(h*SR); i0=max(0,i1-int((.09 if b else .05)*SR)); env[i0:i1]=np.minimum(env[i0:i1],np.linspace(1,.45 if b else .65,i1-i0))
    return out*env
meter=pyln.Meter(SR); rep=[]
for mid,(L,fn) in MOVES.items():
  for st in 'ABC':
    for v in range(3):
      rng=np.random.default_rng(hash((mid,st,v))%2**32)
      out=np.zeros(int((L+.6)*SR),np.float32)
      for src,t,g,r in [(a,b,c*.5,d) for a,b,c,d in fn(st)]+NEW(mid,st)+DEPTH(mid):
        x=CL[src] if isinstance(src,str) else src
        r2=r*(1+rng.uniform(-.06,.06)) if v else r
        x=rs(x,r2); t=max(0,t+(rng.uniform(-.012,.012) if v else 0)); i=int(t*SR)
        x=x[:len(out)-i]; out[i:i+len(x)]+=x*g*(rng.uniform(.9,1.1) if v else 1)
      out=duck(out,mid)
      out=np.tanh(out*1.35)/1.35
      lo=meter.integrated_loudness(out.astype(np.float64))
      out*=10**((-16-lo)/20)
      pk=np.abs(out).max(); lim=10**(-1/20)
      if pk>lim: out*=lim/pk
      fn_=f'mix/{mid}-{st}-{v+1}.mp3'
      subprocess.run(['ffmpeg','-v','quiet','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-b:a','64k',fn_],input=out.tobytes())
      rep.append((fn_,float(round(meter.integrated_loudness(out.astype(np.float64)),1)),float(round(20*np.log10(np.abs(out).max()),2))))
json.dump(rep,open('mix/report.json','w'),indent=0)
print(len(rep), rep[:3], max(r[2] for r in rep))
