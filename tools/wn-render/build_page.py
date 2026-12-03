"""Builds render.html from the concept artifact's HTML (WN1-WN6, claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b).

Usage: python3 build_page.py <artifact.html>   (read the artifact with the Artifact tool's read action)
Keeps the concept's drawing code as it is; stubs out the backdrop, the enemy, the camera shake and
the full-screen dim (those are the game's job), and draws the knight only as WN4's tinted afterimages.
The ElevenLabs audio embedded in the page is dropped (it must not ship as loose files).
"""
import sys

h = open(sys.argv[1]).read()
s = h.index("<script>") + len("<script>")
e = h.index("/* ---------- page wiring")
js = h[s:e].lstrip().lstrip("{")
a = js.index("const EL={")
b = js.index("};", a) + 2
js = js[:a] + "const EL={};" + js[b:]
for n in ["bg", "knight", "enemy", "shadow", "shake"]:
    js = js.replace("function %s(" % n, "function %s_orig(" % n, 1)
cut = "this.cuts.forEach((q,i)=>{const a=t-q.T;if(a<0||a>.4)return;"
assert js.count(cut) == 1
js = js.replace(cut, cut.replace("{const a", "{if(window.ONLY!=null&&i!==window.ONLY)return;const a"))
js = js.replace("c.fillRect(-W,-H,W*3,H*3)", "0")
# partial layers, chosen by window flags from render_all.js (the drawing itself is untouched)
PATCHES = [
    # WN2: the impact without the swing crescent (the action draws its own swing)
    ("const sa=t-.12;if(sa>0&&sa<.35)crescent(", "const sa=t-.12;if(!window.NOCRESC&&sa>0&&sa<.35)crescent("),
    # WN5: HITONLY = only what a hit adds (lit hexes, ripples, flash, sparks), no bubble body or rim
    ("c.fillStyle=g;c.fillRect(bx-r,by-r,r*2,r*2);", "if(!window.HITONLY){c.fillStyle=g;c.fillRect(bx-r,by-r,r*2,r*2)}"),
    ("c.beginPath();for(let i=0;i<6;i++){const an=Math.PI/6", "if(window.HITONLY&&e<=.06)return;c.beginPath();for(let i=0;i<6;i++){const an=Math.PI/6"),
    ("c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,.35);", "if(!window.HITONLY){c.save();c.globalCompositeOperation='lighter';c.strokeStyle=rgba(RD,.35);"),
    ("c.ellipse(bx,ky,r*.95,r*.17,0,0,TAU);c.stroke();c.restore();", "c.ellipse(bx,ky,r*.95,r*.17,0,0,TAU);c.stroke();c.restore()}"),
    # WN6: PART 'burst' (no stun stars) or 'stars' (only the stars)
    ("if(stun){", "if(stun&&window.PART!=='burst'){"),
    ("if(a>=0&&a<.38){const k=eo(a/.38)", "if(window.PART!=='stars'&&a>=0&&a<.38){const k=eo(a/.38)"),
    ("sparks(c,mx,my,a,H*.22,this.P.sp,1.2);shards(c,mx,my,a,H*.18,this.P.sh,2);", "if(window.PART!=='stars'){sparks(c,mx,my,a,H*.22,this.P.sp,1.2);shards(c,mx,my,a,H*.18,this.P.sh,2)}"),
    ("if(a>=0&&a<.2){const k=eo(a/.2),l=", "if(window.PART!=='stars'&&a>=0&&a<.2){const k=eo(a/.2),l="),
]
for old, new in PATCHES:
    assert js.count(old) == 1, old
    js = js.replace(old, new)
stubs = """
function bg(){}
function shadow(){}
function enemy(){}
function shake(){}
function knight(c,x,y,s,o){if(o&&o.tint)return knight_orig(c,x,y,s,o)}
window.FX=FX;window.renderFX=function(i,t,W,H,cv){const c=cv.getContext('2d');c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,W,H);c.save();FX[i].draw(c,W,H,t);c.restore()};
FX.forEach(f=>f.init&&f.init());
"""
page = '<!doctype html><html><body style="margin:0;background:transparent"><canvas id=cv></canvas><script>{' + js + stubs + "}</script></body></html>"
open("render.html", "w").write(page)
