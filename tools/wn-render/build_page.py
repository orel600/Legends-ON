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
