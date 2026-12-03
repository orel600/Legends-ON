# New sprite sheets and decals for the Archer / Mage / Assassin previews (same 4x4 flipbook layout as the Tank's tex.py)
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
def save(a,n): Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8),'L').save('tex/'+n+'.png',optimize=True)
def grid(f,n=128):
    s=np.zeros((n*4,n*4))
    for i in range(16):
        y,x=divmod(i,4); s[y*n:(y+1)*n,x*n:(x+1)*n]=f(i/15,i,n)
    return s
yy,xx=np.mgrid[0:128,0:128]/127*2-1; rr=np.hypot(xx,yy); th=np.arctan2(yy,xx)
def glowify(img,b=5,k=.85):
    g=img.filter(ImageFilter.GaussianBlur(b)); return np.maximum(np.asarray(img)/255,np.asarray(g)/255*k)
# star: 4-point twinkle that flares then shrinks (flipbook)
def star(p,i,n):
    s=np.sin(np.pi*min(1,p*1.3))**.6
    rays=np.exp(-np.abs(xx)/(.03+.02*s))*np.exp(-np.abs(yy)/(.55*s+.05))+np.exp(-np.abs(yy)/(.03+.02*s))*np.exp(-np.abs(xx)/(.55*s+.05))
    d=np.exp(-np.abs(xx+yy)/.03)*np.exp(-np.abs(xx-yy)/(.25*s+.02))+np.exp(-np.abs(xx-yy)/.03)*np.exp(-np.abs(xx+yy)/(.25*s+.02))
    return (rays+.45*d+np.exp(-(rr/(.12*s+.02))**2))*s
save(grid(star),'star')
# feathers: 16 feather shapes (pick a frame at random)
def feathers():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s)
    for i in range(16):
        y,x=divmod(i,4); cx,cy=x*128+64,y*128+64; rg=np.random.default_rng(200+i); L=44+rg.integers(0,12); bend=rg.uniform(-.25,.25)
        pts=[]
        for k in range(21):
            t=k/20; px=cx+bend*40*np.sin(t*np.pi); py=cy+L-2*L*t; pts.append((px,py))
        d.line(pts,fill=255,width=3)
        for k in range(2,19):
            t=k/20; px,py=pts[k]; w=(16+rg.uniform(-3,3))*np.sin(t*np.pi)**.7
            if rg.random()<.15: continue
            d.line([px,py,px-w,py+w*.55],fill=200,width=3); d.line([px,py,px+w,py+w*.55],fill=200,width=3)
    return glowify(s,4,.7)
save(feathers(),'feather')
# crystal shards: 16 angular shards
def shards():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s)
    for i in range(16):
        y,x=divmod(i,4); cx,cy=x*128+64,y*128+64; rg=np.random.default_rng(300+i)
        L=rg.uniform(30,54); w=rg.uniform(9,17); a=rg.uniform(0,np.pi)
        pts=[(0,-L),(w,-L*.2),(w*.6,L*.6),(0,L*.8),(-w*.7,L*.4),(-w,-L*.3)]
        P=[(cx+px*np.cos(a)-py*np.sin(a),cy+px*np.sin(a)+py*np.cos(a)) for px,py in pts]
        d.polygon(P,fill=140,outline=255,width=3); d.line([P[0],P[3]],fill=255,width=2)
    return glowify(s,5,.8)
save(shards(),'shard')
# crescent slash: an arc that sweeps then thins (flipbook)
def slash(p,i,n):
    r0=.72; w=.16*(1-p)**.8+.01; arc=np.exp(-((rr-r0)/w)**2)
    a0=-2.4+3.2*min(1,p*2.2); a1=-2.4+3.6*min(1,p*1.2+.2)
    ang=th; m=np.clip((ang-(-2.4))/(a1+2.4+1e-3),0,1); mask=(ang>-2.4)&(ang<a1)
    tip=np.clip(1-np.abs(ang-a1)*1.5,0,1)
    return arc*mask*(.35+.65*m)*(1-p)**.5+arc*tip*.6*(1-p)
save(grid(slash),'slash')
# ink tendril puff: smoke that tears into strands
def noise(n,sc,seed):
    g=np.random.default_rng(seed).random((sc,sc)); im=Image.fromarray((g*255).astype(np.uint8)).resize((n,n),Image.BICUBIC); return np.asarray(im)/255
nz=noise(128,6,1)*.5+noise(128,13,2)*.3+noise(128,25,3)*.2
def ink(p,i,n):
    swirl=np.sin(th*5+rr*9+nz*6+p*4)*.5+.5
    return np.clip((1-rr/(.4+.55*p))*1.7-nz*(.4+p)-(1-swirl)*(.2+.8*p),0,1)*(1-p)**.6
save(grid(ink),'ink')
# decals 256
def dec(draw,blur=5):
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s); draw(d); a=glowify(s,blur,.9)
    return np.asarray(Image.fromarray((a*255).astype(np.uint8)).resize((256,256),Image.LANCZOS))/255
def hexsigil(d):
    for r,w in [(244,7),(200,3)]: d.ellipse([256-r,256-r,256+r,256+r],outline=255,width=w)
    for k in (0,1):
        P=[(256+200*np.cos(a+k*np.pi/6),256+200*np.sin(a+k*np.pi/6)) for a in np.arange(6)*np.pi/3]; d.polygon(P,outline=255,width=4)
    P=[(256+115*np.cos(a),256+115*np.sin(a)) for a in np.arange(6)*np.pi/3+np.pi/6]; d.polygon(P,outline=255,width=5)
    for a in np.arange(6)*np.pi/3: d.line([256,256,256+200*np.cos(a),256+200*np.sin(a)],fill=180,width=3)
    for a in np.arange(12)*np.pi/6: cx,cy=256+222*np.cos(a),256+222*np.sin(a); d.ellipse([cx-7,cy-7,cx+7,cy+7],fill=255)
    d.ellipse([226,226,286,286],outline=255,width=5)
save(dec(hexsigil),'hexsigil')
def starsigil(d):
    rg=np.random.default_rng(12); d.ellipse([16,16,496,496],outline=255,width=5)
    pts=[(256+rg.uniform(60,210)*np.cos(a),256+rg.uniform(60,210)*np.sin(a)) for a in np.sort(rg.uniform(0,2*np.pi,9))]
    for i in range(len(pts)): d.line([pts[i],pts[(i+1)%len(pts)]],fill=170,width=3)
    for i in range(0,9,3): d.line([pts[i],(256,256)],fill=150,width=2)
    for x,y in pts+[(256,256)]:
        for L in (22,10): pass
        d.line([x-20,y,x+20,y],fill=255,width=4); d.line([x,y-20,x,y+20],fill=255,width=4); d.ellipse([x-6,y-6,x+6,y+6],fill=255)
    for a in np.arange(36)*np.pi/18: cx,cy=256+236*np.cos(a),256+236*np.sin(a); d.line([cx,cy,256+222*np.cos(a),256+222*np.sin(a)],fill=255,width=3)
save(dec(starsigil),'starsigil')
def clawmark(d):
    rg=np.random.default_rng(4)
    for k in range(3):
        o=(k-1)*70; pts=[(120+o+rg.uniform(-5,5)+i*14,60+i*40) for i in range(11)]
        for i in range(10): d.line([pts[i],pts[i+1]],fill=255,width=int(4+14*np.sin(np.pi*i/10)))
    for k in range(3):
        o=(k-1)*70; pts=[(400+o-i*14,60+i*40) for i in range(11)]
        for i in range(10): d.line([pts[i],pts[i+1]],fill=230,width=int(3+11*np.sin(np.pi*i/10)))
save(dec(clawmark,4),'clawmark')
print('ok')
