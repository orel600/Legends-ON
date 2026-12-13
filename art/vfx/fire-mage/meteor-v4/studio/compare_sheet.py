import json, subprocess, sys, os
from PIL import Image, ImageDraw, ImageFont
D="C:/Orel claude/creative-work/fire-mage/meteor-v4/film/daylight"; R="C:/Orel claude/creative-work/fire-mage/refs/meteor"
st=json.load(open(D+"/daylight.json"))["cast_start_in_M_full"]
CF="C:/Orel claude/creative-work/fire-mage/meteor-v4/film/capfix"
def fr(view,t,mv):
    if view in ("side","gameplay"):
        out=f"{os.environ['TEMP']}/cmpf_{view}_{t}.png"
        subprocess.run(["ffmpeg","-v","error","-y","-ss",f"{1.4+t:.3f}","-i",f"{CF}/{view}/N_full.mp4","-frames:v","1","-vf","scale=640:-1",out])
        return Image.open(out).convert("RGB")
    out=f"{os.environ['TEMP']}/cmp_{view}_{t}.png"
    subprocess.run(["ffmpeg","-v","error","-y","-ss",f"{st[view]+t:.3f}","-i",f"{D}/{view}/{mv}_full.mp4","-frames:v","1","-vf","scale=640:-1",out])
    return Image.open(out).convert("RGB")
W,H=640,360
def fit(im):
    im=im.copy(); im.thumbnail((W,H)); c=Image.new("RGB",(W,H),(16,16,16)); c.paste(im,((W-im.width)//2,(H-im.height)//2)); return c
rows=[("REFS 060 / 067 / 068",[Image.open(R+"/ref060.png"),Image.open(R+"/ref067.png"),Image.open(R+"/ref068.png")]),
      ("V3 archived, side (daylight)",[fr("v3_side",0.5,"M"),fr("v3_side",1.3,"M"),fr("v3_side",3.0,"M")]),
      ("V4  side (daylight)",[fr("side",1.6,"N"),fr("side",2.1,"N"),fr("side",3.0,"N")]),
      ("V4  gameplay (daylight)",[fr("gameplay",1.8,"N"),fr("gameplay",2.1,"N"),fr("gameplay",3.0,"N")]),
      ("V4  trajectory (daylight)",[fr("trajectory",1.3,"N"),fr("trajectory",2.1,"N"),fr("trajectory",3.0,"N")])]
LW=220; out=Image.new("RGB",(LW+3*W,len(rows)*H+30),(10,10,10)); d=ImageDraw.Draw(out)
try: f=ImageFont.truetype("arial.ttf",22)
except: f=None
for i,h in enumerate(["flight / descent","impact","dissipation"]): d.text((LW+i*W+8,4),h,fill=(255,200,120),font=f)
for r,(lab,ims) in enumerate(rows):
    d.text((8,30+r*H+H//2-12),lab,fill=(255,255,255),font=f)
    for c,im in enumerate(ims): out.paste(fit(im),(LW+c*W,30+r*H))
out.save(sys.argv[1],quality=88); print(sys.argv[1])
