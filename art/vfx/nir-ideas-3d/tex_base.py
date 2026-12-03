import numpy as np
from PIL import Image, ImageDraw, ImageFilter
R=np.random.default_rng(7)
def save(a,n): Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8),'L').save('tex/'+n+'.png',optimize=True)
def grid(f,n=128):
    s=np.zeros((n*4,n*4))
    for i in range(16):
        y,x=divmod(i,4); s[y*n:(y+1)*n,x*n:(x+1)*n]=f(i/15,i,n)
    return s
yy,xx=np.mgrid[0:128,0:128]/127*2-1; rr=np.hypot(xx,yy); th=np.arctan2(yy,xx)
def noise(n,sc,seed):
    g=np.random.default_rng(seed).random((sc,sc)); im=Image.fromarray((g*255).astype(np.uint8)).resize((n,n),Image.BICUBIC)
    return np.asarray(im)/255
N=[noise(128,s,k) for k,s in enumerate([5,9,17])]
nz=(N[0]*.5+N[1]*.3+N[2]*.2)
# smoke puff: grows, erodes
save(grid(lambda p,i,n: np.clip((1-rr/(.45+.5*p))*1.6 - (nz*1.2)*(0.3+p) ,0,1)*(1-p)**.7),'smoke')
# flash: star burst
def flash(p,i,n):
    core=np.exp(-(rr/(.12+.5*p))**2); rays=np.exp(-(rr/(.25+.7*p))**1.2)*(np.abs(np.cos(th*4))**12+np.abs(np.cos(th*4+.39))**24*.6)
    return (core+rays*1.2)*(1-p)**1.4
save(grid(flash),'flash')
# spark/ember: soft dot with flicker shrink
save(grid(lambda p,i,n: np.exp(-(rr/(.35*(1-p*.7)))**2)*(1-p)**.5 + np.exp(-(rr/.08)**2)*(1-p)),'ember')
# void wisp: swirl contracting arms
def wisp(p,i,n):
    a=np.sin(3*th+rr*7-p*9)*.5+.5
    return np.clip(a**3*np.exp(-((rr-(.7-.5*p))/.18)**2)*1.5,0,1)*(np.sin(np.pi*p))**.5
save(grid(wisp),'wisp')
# runes: 16 glyphs
def glyphs():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s)
    for i in range(16):
        y,x=divmod(i,4); cx,cy=x*128+64,y*128+64; rg=np.random.default_rng(100+i)
        d.line([cx,cy-44,cx,cy+44],fill=255,width=9)
        for k in range(rg.integers(2,4)):
            yy_=cy-36+rg.integers(0,72); dx=rg.choice([-1,1])*rg.integers(18,34)
            d.line([cx,yy_,cx+dx,yy_+rg.integers(-26,26)],fill=255,width=8)
        if rg.random()<.5: d.polygon([(cx,cy-50),(cx+12,cy-36),(cx,cy-22),(cx-12,cy-36)],outline=255,width=5)
    g=s.filter(ImageFilter.GaussianBlur(6)); a=np.maximum(np.asarray(s)/255,np.asarray(g)/255*.8)
    return a
save(glyphs(),'runes')
# crack decal 256
def crack():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s)
    rg=np.random.default_rng(3)
    for k in range(11):
        a=k/11*2*np.pi+rg.uniform(-.2,.2); x,y=256,256; w=14
        for st in range(9):
            a+=rg.uniform(-.45,.45); L=rg.uniform(18,34); nx,ny=x+np.cos(a)*L,y+np.sin(a)*L
            d.line([x,y,nx,ny],fill=255,width=max(2,int(w))); x,y=nx,ny; w*=.8
            if rg.random()<.3:
                b=a+rg.choice([-1,1])*rg.uniform(.5,1); d.line([x,y,x+np.cos(b)*30,y+np.sin(b)*30],fill=200,width=max(2,int(w*.7)))
    g=s.filter(ImageFilter.GaussianBlur(7)); a=np.maximum(np.asarray(s)/255,np.asarray(g)/255*.9)
    return np.asarray(Image.fromarray((a*255).astype(np.uint8)).resize((256,256),Image.LANCZOS))/255
save(crack(),'crack')
# rune circle 256
def circle():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s)
    for r,w in [(240,8),(206,4),(120,5)]: d.ellipse([256-r,256-r,256+r,256+r],outline=255,width=w)
    for k in range(3):
        pts=[(256+206*np.cos(a),256+206*np.sin(a)) for a in np.arange(3)*2*np.pi/3+k*np.pi/3*0+np.pi/2]
    for off in (np.pi/2,-np.pi/2):
        pts=[(256+206*np.cos(a+off),256+206*np.sin(a+off)) for a in np.arange(3)*2*np.pi/3]; d.polygon(pts,outline=255,width=5)
    rg=np.random.default_rng(9)
    for k in range(24):
        a=k/24*2*np.pi; cx,cy=256+223*np.cos(a),256+223*np.sin(a)
        d.line([cx-6*np.sin(a),cy+6*np.cos(a),cx+6*np.sin(a),cy-6*np.cos(a)],fill=255,width=3)
        if k%3==0: d.rectangle([cx-4,cy-4,cx+4,cy+4],fill=255)
    g=s.filter(ImageFilter.GaussianBlur(5)); a=np.maximum(np.asarray(s)/255,np.asarray(g)/255*.9)
    return np.asarray(Image.fromarray((a*255).astype(np.uint8)).resize((256,256),Image.LANCZOS))/255
save(circle(),'runecircle')
# ring gradient (shockwave) 256: bright inner edge falloff outward along u
u=np.linspace(0,1,256); ringg=np.tile((np.exp(-((u-.75)/.08)**2)+ .4*np.clip((u-.3)/.45,0,1)**2*(u<.75))[None,:],(16,1))
save(ringg,'ringgrad')
# glow dot 128
save(np.exp(-(rr/.5)**2*2.5),'glow')
print('ok')
