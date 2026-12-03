# Extra flipbooks / decals for the Nir-ideas preview (same 4x4 grid convention as tex_base.py).
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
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
# flame tongue: rises, licks, breaks up (16 frames)
def flame(p,i,n):
    nz=noise(128,7,40+i)*.6+noise(128,15,80+i)*.4
    y=(yy+1)/2  # 0 top .. 1 bottom
    w=(.55-.35*(1-y))*(1-.4*p)
    body=np.clip(1-np.abs(xx+.15*np.sin(yy*4+p*9))/np.maximum(w,.05),0,1)*np.clip(y*1.4-.1-p*.5,0,1)
    return np.clip(body*1.5-(nz*.9)*(.35+p*.9),0,1)*(1-p)**.6
save(grid(flame),'flame')
# frost crystal shard sprite (single, 128): a long diamond with facets
s=Image.new('L',(128,128)); d=ImageDraw.Draw(s)
d.polygon([(64,4),(84,64),(64,124),(44,64)],fill=150); d.polygon([(64,4),(84,64),(64,70)],fill=255); d.line([(64,4),(64,124)],fill=230,width=3)
g=s.filter(ImageFilter.GaussianBlur(3)); save(np.maximum(np.asarray(s)/255,np.asarray(g)/255*.8),'shard')
# frost decal 256: branching ice ferns radiating out
def frost():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s); rg=np.random.default_rng(11)
    def branch(x,y,a,L,w,depth):
        if depth==0 or L<6: return
        nx,ny=x+np.cos(a)*L,y+np.sin(a)*L; d.line([x,y,nx,ny],fill=255,width=max(1,int(w)))
        for k in (1,2,3):
            px,py=x+(nx-x)*k/4,y+(ny-y)*k/4
            for sgn in (-1,1): branch(px,py,a+sgn*rg.uniform(.7,1.0),L*.35,w*.6,depth-1)
        branch(nx,ny,a+rg.uniform(-.2,.2),L*.7,w*.8,depth-1)
    for k in range(9): branch(256,256,k/9*2*np.pi+rg.uniform(-.15,.15),70,7,3)
    g=s.filter(ImageFilter.GaussianBlur(5)); a=np.maximum(np.asarray(s)/255,np.asarray(g)/255*.9)
    return np.asarray(Image.fromarray((a*255).astype(np.uint8)).resize((256,256),Image.LANCZOS))/255
save(frost(),'frost')
# status mark icons sheet (4x4, 128 each): 0 eye (exposed), 1 reticle (marked), 2 drop (poison), 3 shield, 4 fang (fury), 5 flame pip, 6 plus (heal), 7 star burst (crit)
def icons():
    s=Image.new('L',(512,512)); d=ImageDraw.Draw(s)
    def c(i): y,x=divmod(i,4); return x*128+64,y*128+64
    x,y=c(0); d.ellipse([x-50,y-26,x+50,y+26],outline=255,width=9); d.ellipse([x-17,y-17,x+17,y+17],fill=255)
    x,y=c(1); d.ellipse([x-44,y-44,x+44,y+44],outline=255,width=8); [d.line(l,fill=255,width=8) for l in ([x,y-58,x,y-26],[x,y+26,x,y+58],[x-58,y,x-26,y],[x+26,y,x+58,y])]; d.ellipse([x-8,y-8,x+8,y+8],fill=255)
    x,y=c(2); d.polygon([(x,y-54),(x+34,y+6),(x-34,y+6)],fill=255); d.ellipse([x-36,y-24,x+36,y+48],fill=255)
    x,y=c(3); d.polygon([(x-44,y-46),(x+44,y-46),(x+44,y),(x,y+54),(x-44,y)],outline=255,width=9); d.line([x,y-40,x,y+40],fill=255,width=6)
    x,y=c(4); [d.polygon([(x+dx-16,y-40),(x+dx+16,y-40),(x+dx,y+50)],fill=255) for dx in (-26,26)]
    x,y=c(5); d.polygon([(x,y-56),(x+30,y),(x+22,y+40),(x,y+52),(x-22,y+40),(x-30,y)],fill=255)
    x,y=c(6); d.rectangle([x-12,y-46,x+12,y+46],fill=255); d.rectangle([x-46,y-12,x+46,y+12],fill=255)
    x,y=c(7); pts=[]; [pts.append((x+np.cos(a)*(56 if k%2==0 else 20),y+np.sin(a)*(56 if k%2==0 else 20))) for k,a in enumerate(np.arange(16)*np.pi/8)]; d.polygon(pts,fill=255)
    g=s.filter(ImageFilter.GaussianBlur(5)); return np.maximum(np.asarray(s)/255,np.asarray(g)/255*.85)
save(icons(),'icons')
print('ok')
