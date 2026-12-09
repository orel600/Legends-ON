"""polished clip.json -> the repo's .rbxmx (Full + its Windup/Strike/Recover phase clips), poses replaced in place."""
import json, sys, glob, os, xml.etree.ElementTree as ET
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from polish import Clip
K="C:/Orel claude/roblox-game-warrior-overhaul/art/char/warrior/anims/kfs/"
def mat(q):
    w,x,y,z=q/np.linalg.norm(q)
    return [[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
def write(path, clip, offset):
    tree=ET.parse(path); ks=tree.getroot().find("Item"); n=0
    for kf in ks.findall("Item[@class='Keyframe']"):
        t=float(kf.find("Properties/float[@name='Time']").text)+offset
        for p in kf.iter("Item"):
            if p.get("class")!="Pose": continue
            pr=p.find("Properties")
            if float(pr.find("float[@name='Weight']").text)<=0: continue
            b=pr.find("string[@name='Name']").text
            v=clip.at(b,t*60)
            if v is None: continue
            cf=pr.find("CoordinateFrame[@name='CFrame']"); m=mat(np.array(v[3:]))
            for k,val in zip("XYZ",v[:3]): cf.find(k).text=repr(round(float(val),6))
            for i in range(3):
                for j in range(3): cf.find(f"R{i}{j}").text=repr(round(float(m[i][j]),7))
            n+=1
    tree.write(path, encoding="utf-8", xml_declaration=False)
    return n
for f in sorted(glob.glob("out/*.clip.json")):
    c=Clip(f); name=c.c["name"]
    mk={m[1]:m[0] for m in c.c["markers"]}
    print(name, write(K+name+".rbxmx", c, 0.0))
    if name.endswith("_Full"):
        base=name[:-5]
        for ph,off in (("Windup",0.0),("Strike",mk.get("StrikeStart")),("Recover",mk.get("RecoverStart"))):
            p=K+base+"_"+ph+".rbxmx"
            if os.path.exists(p) and off is not None: print("  ",ph, write(p, c, off))
