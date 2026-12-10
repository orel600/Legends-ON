"""rig-animator polish of ARI's dense clips (Bone.Transform per frame), phase marker times untouched.
ops per clip (from the motion check's verdicts):
  lag:    hips lead; chest +1, upper arm +2, lower arm/hand +3 frames up to the hit, caught up 0.15 s later
  smooth: [(t0,t1,bones)] quaternion smoothing (5-tap) across a corner / hitch
  ease:   [(t0,t1,mix)] smoothstep time-remap of a constant-speed span (endpoints fixed)
  settle: s   the last s seconds arrive with zero speed (ease-out time-remap)
  anti:   (t_hit, bones, amount)  a short draw-back against the strike direction before t_hit"""
import json, math, sys
import numpy as np
def qn(q): q=np.array(q,float); return q/np.linalg.norm(q)
def qmul(a,b):
    w1,x1,y1,z1=a; w2,x2,y2,z2=b
    return np.array([w1*w2-x1*x2-y1*y2-z1*z2, w1*x2+x1*w2+y1*z2-z1*y2, w1*y2-x1*z2+y1*w2+z1*x2, w1*z2+x1*y2-y1*x2+z1*w2])
def yawsplit(q):
    q=qn(q); w,x,y,z=q
    yaw=math.atan2(2*(w*y+x*z),1-2*(y*y+x*x))
    r=qmul(np.array([math.cos(-yaw/2),0,math.sin(-yaw/2),0]),q)
    return yaw,qn(r)
def qinv(q): return np.array([q[0],-q[1],-q[2],-q[3]])
def slerp(a,b,t):
    a=qn(a);b=qn(b);d=a@b
    if d<0: b=-b;d=-d
    if d>0.9995: return qn(a+(b-a)*t)
    th=math.acos(min(1,d)); return (a*math.sin((1-t)*th)+b*math.sin(t*th))/math.sin(th)
def qpow(q,k):
    q=qn(q)
    if q[0]<0: q=-q
    th=math.acos(min(1,q[0])); s=math.sin(th)
    if s<1e-6: return np.array([1.,0,0,0])
    ax=q[1:]/s; return np.concatenate([[math.cos(th*k)],ax*math.sin(th*k)])
class Clip:
    def __init__(s,path): s.c=json.load(open(path)); s.F=s.c["frames"]; s.n=len(s.F)
    def at(s,b,f):  # fractional frame sample
        f=max(0,min(s.n-1,f)); i=int(math.floor(f)); j=min(s.n-1,i+1); u=f-i
        A=s.F[i].get(b); B=s.F[j].get(b)
        if A is None: return None
        p=[A[k]+(B[k]-A[k])*u for k in range(3)]
        ya,ra=yawsplit(A[3:]); yb,rb=yawsplit(B[3:])
        dy=(yb-ya+math.pi)%(2*math.pi)-math.pi
        if abs(dy)>math.radians(40):   # a fast spin: yaw on its own, the short way per frame, residual by slerp
            y=ya+dy*u; q=qmul(np.array([math.cos(y/2),0,math.sin(y/2),0]),slerp(ra,rb,u))
        else:
            q=slerp(A[3:],B[3:],u)
        return p+list(q)
    def remap(s,fn,bones=None):  # new frame f = old at fn(f)
        bones=bones or sorted({b for fr in s.F for b in fr})
        new=[dict(fr) for fr in s.F]
        for f in range(s.n):
            for b in bones:
                v=s.at(b,fn(f,b))
                if v is not None: new[f][b]=[round(x,5) for x in v]
        s.F=new; s.c["frames"]=new
LAG={"UpperTorso":1,"Head":2,"RightUpperArm":2,"LeftUpperArm":2,"RightLowerArm":3,"LeftLowerArm":3,"RightHand":3,"LeftHand":3}
def lag(c,hit,scale=1.0):
    H=hit*60; C=H+9
    def fn(f,b):
        d=LAG.get(b,0)*scale
        w=1.0 if f<=H else max(0.0,1-(f-H)/(C-H))
        return f-d*w if f>d else f*(1-d*w/max(d,1e-6)) if False else max(0,f-d*w)
    c.remap(fn)
def smooth(c,t0,t1,bones,passes=2):
    for _ in range(passes):
        new=[dict(fr) for fr in c.F]
        for f in range(max(1,int(t0*60)),min(c.n-1,int(t1*60)+1)):
            for b in bones:
                if b not in c.F[f]: continue
                q=np.zeros(4); ref=np.array(c.F[f][b][3:]); p=np.zeros(3); W=0
                for k,w in ((-2,1),(-1,2),(0,3),(1,2),(2,1)):
                    g=max(0,min(c.n-1,f+k)); x=np.array(c.F[g][b][3:])
                    if x@ref<0: x=-x
                    q+=w*x; p+=w*np.array(c.F[g][b][:3]); W+=w
                new[f][b]=[round(v,5) for v in list(p/W)+list(qn(q))]
        c.F=new; c.c["frames"]=new
def ease(c,t0,t1,mix):
    a,b=t0*60,t1*60
    def fn(f,_):
        if f<=a or f>=b: return f
        u=(f-a)/(b-a); v=u*u*(3-2*u); return a+(b-a)*((1-mix)*u+mix*v)
    c.remap(fn)
def settle(c,sec):
    L=c.n-1; a=L-sec*60
    def fn(f,_):
        if f<=a: return f
        u=(f-a)/(L-a)
        # speed at a kept (slope 1 in frames), zero at the end: cubic hermite
        span=L-a; return a+span*(u*(1-u)**2*1+ (3*u*u-2*u**3)*1)
    c.remap(fn)
def anti(c,hit,bones,amount,width=0.1):
    H=int(round(hit*60)); W=int(width*60)
    new=[dict(fr) for fr in c.F]
    for b in bones:
        if b not in c.F[H]: continue
        qh=np.array(c.F[H][b][3:]); q2=np.array(c.F[min(c.n-1,H+3)][b][3:])
        dq=qmul(qinv(qh),q2)     # strike direction (local)
        back=qpow(dq,-amount)    # against it
        for f in range(max(0,H-W),H+1):
            u=(f-(H-W))/W; bump=(u/0.8)**2 if u<0.8 else (1-u)/0.2
            bump=max(0,min(1,bump))
            q=np.array(c.F[f][b][3:]); q=qmul(q,qpow(back,bump))
            new[f][b]=c.F[f][b][:3]+[round(x,5) for x in qn(q)]
    c.F=new; c.c["frames"]=new
def flow(c,t0,t1):
    a,b=int(round(t0*60)),int(round(t1*60))
    for f in range(a+1,b):
        u=(f-a)/(b-a)
        for bn in c.F[f]:
            A=c.F[a].get(bn); B=c.F[b].get(bn)
            if A is None or B is None: continue
            c.F[f][bn]=[round(A[k]+(B[k]-A[k])*u,5) for k in range(3)]+[round(x,5) for x in slerp(A[3:],B[3:],u)]
def even(c,t0,t1,drv):
    """re-time [t0,t1] so the driver bone's turn progresses on an ease-in-out (spreads a crammed spin)"""
    a,b=int(round(t0*60)),int(round(t1*60))
    cum=[0.0]
    for f in range(a+1,b+1):
        ya,_=yawsplit(c.F[f-1][drv][3:]); yb,_=yawsplit(c.F[f][drv][3:])
        dy=abs((yb-ya+math.pi)%(2*math.pi)-math.pi)
        x=np.array(c.F[f-1][drv][3:]); y=np.array(c.F[f][drv][3:])
        cum.append(cum[-1]+max(dy,2*math.acos(min(1,abs(x@y))))+1e-4)
    T=cum[-1]
    def src(f,_):
        if f<=a or f>=b: return f
        u=(f-a)/(b-a); g=T*(u*(1-u)**2+3*u*u-2*u**3)
        for i in range(1,len(cum)):
            if cum[i]>=g: return a+i-1+(g-cum[i-1])/(cum[i]-cum[i-1])
        return b
    c.remap(src)
def unwind(c,t0,b):
    """the recover turns back the SHORT way, eased, instead of spinning the accumulated turns off"""
    a=int(round(t0*60)); L=c.n-1
    ya,_=yawsplit(c.F[a][b][3:]); ye,_=yawsplit(c.F[L][b][3:])
    d=(ye-ya+math.pi)%(2*math.pi)-math.pi
    for f in range(a,L+1):
        u=(f-a)/max(1,L-a); e=u*u*(3-2*u)
        _,r=yawsplit(c.F[f][b][3:]); y=ya+d*e
        q=qmul(np.array([math.cos(y/2),0,math.sin(y/2),0]),r)
        c.F[f][b]=c.F[f][b][:3]+[round(x,5) for x in qn(q)]
if __name__=="__main__":
    src,out,ops=sys.argv[1],sys.argv[2],json.loads(sys.argv[3])
    c=Clip(src)
    for op in ops:
        k=op[0]
        if k=="lag": lag(c,op[1],op[2] if len(op)>2 else 1.0)
        elif k=="smooth": smooth(c,op[1],op[2],op[3],op[4] if len(op)>4 else 2)
        elif k=="ease": ease(c,op[1],op[2],op[3])
        elif k=="settle": settle(c,op[1])
        elif k=="flow": flow(c,op[1],op[2])
        elif k=="unwind": unwind(c,op[1],op[2] if len(op)>2 else "LowerTorso")
        elif k=="even": even(c,op[1],op[2],op[3] if len(op)>3 else "LowerTorso")
        elif k=="anti": anti(c,op[1],op[2],op[3],op[4] if len(op)>4 else 0.1)
    json.dump(c.c,open(out,"w")); print("ok",out)
