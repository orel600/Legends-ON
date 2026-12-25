"""KeyframeSequence (.rbxmx) -> rig-animator clip.json (frames of Bone.Transform at 60 fps), markers kept."""
import json, sys, re, math, xml.etree.ElementTree as ET
import numpy as np
def quat(m):
    t=m[0,0]+m[1,1]+m[2,2]
    if t>0:
        s=math.sqrt(t+1)*2; return [0.25*s,(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s]
    i=int(np.argmax([m[0,0],m[1,1],m[2,2]]))
    if i==0:
        s=math.sqrt(1+m[0,0]-m[1,1]-m[2,2])*2; return [(m[2,1]-m[1,2])/s,0.25*s,(m[0,1]+m[1,0])/s,(m[0,2]+m[2,0])/s]
    if i==1:
        s=math.sqrt(1+m[1,1]-m[0,0]-m[2,2])*2; return [(m[0,2]-m[2,0])/s,(m[0,1]+m[1,0])/s,0.25*s,(m[1,2]+m[2,1])/s]
    s=math.sqrt(1+m[2,2]-m[0,0]-m[1,1])*2; return [(m[1,0]-m[0,1])/s,(m[0,2]+m[2,0])/s,(m[1,2]+m[2,1])/s,0.25*s]
def slerp(a,b,t):
    a=np.array(a);b=np.array(b);d=a@b
    if d<0: b=-b;d=-d
    if d>0.9995: r=a+(b-a)*t; return list(r/np.linalg.norm(r))
    th=math.acos(d); return list((a*math.sin((1-t)*th)+b*math.sin(t*th))/math.sin(th))
def load(path):
    root=ET.parse(path).getroot(); ks=root.find("Item")
    name=ks.find("Properties/string[@name='Name']").text
    keys=[]; markers=[]
    for kf in ks.findall("Item[@class='Keyframe']"):
        t=float(kf.find("Properties/float[@name='Time']").text); pose={}
        for p in kf.iter("Item"):
            if p.get("class")=="Pose":
                pr=p.find("Properties"); w=float(pr.find("float[@name='Weight']").text)
                if w<=0: continue
                cf=pr.find("CoordinateFrame[@name='CFrame']"); g=lambda k: float(cf.find(k).text)
                m=np.array([[g("R00"),g("R01"),g("R02")],[g("R10"),g("R11"),g("R12")],[g("R20"),g("R21"),g("R22")]])
                pose[pr.find("string[@name='Name']").text]=([g("X"),g("Y"),g("Z")],quat(m))
            if p.get("class")=="KeyframeMarker":
                pr=p.find("Properties"); markers.append({"t":t,"name":pr.find("string[@name='Name']").text})
        keys.append((t,pose))
    keys.sort(key=lambda k:k[0])
    return name,keys,markers
def sample(keys,t,bone):
    prev=None
    for kt,p in keys:
        if bone in p:
            if kt>=t:
                if prev is None or kt==prev[0]: return p[bone]
                u=(t-prev[0])/(kt-prev[0]); a,b=prev[1],p[bone]
                return ([a[0][i]+(b[0][i]-a[0][i])*u for i in range(3)], slerp(a[1],b[1],u))
            prev=(kt,p[bone])
    return prev[1] if prev else None
if __name__=="__main__":
    src,out=sys.argv[1],sys.argv[2]
    name,keys,markers=load(src)
    L=keys[-1][0]; bones=sorted({b for _,p in keys for b in p})
    frames=[]
    for f in range(int(round(L*60))+1):
        t=min(f/60,L); fr={}
        for b in bones:
            s=sample(keys,t,b)
            if s: fr[b]=[round(x,5) for x in s[0]]+[round(x,5) for x in s[1]]
        frames.append(fr)
    ev=[{"t":m["t"],"name":m["name"]} for m in markers]
    clip={"name":name,"rig":"SwordFighterRig","fps":60,"loop":False,"length":L,"speed":1.0,"priority":"Action","nodes":bones,
          "markers":ev,"checks":[],"keys":[],"feel":"snap","strikes":[],"touch":[],"hitstop":[],"hits":[],"frames":frames}
    json.dump(clip,open(out,"w"))
    print(name, round(L,3), len(frames), "frames", len(keys), "keys", "markers", [m["name"]+"@"+str(round(m["t"],2)) for m in ev])
