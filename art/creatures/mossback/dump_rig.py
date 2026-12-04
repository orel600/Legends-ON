import sys, json, xml.etree.ElementTree as ET, numpy as np
src, name, out = sys.argv[1:4]
root = ET.parse(src).getroot()
def props(it):
    return it.find('Properties')
def pname(it):
    p = props(it); e = p.find("string[@name='Name']") if p is not None else None
    return e.text if e is not None else None
def cf(it, tag='CFrame'):
    p = props(it)
    for e in p:
        if e.get('name') == tag and e.tag == 'CoordinateFrame':
            return [float(e.find(k).text) for k in ('X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22')]
def vec(it, tag):
    for e in props(it):
        if e.get('name') == tag:
            return [float(e.find(k).text) for k in 'XYZ']
models = [it for it in root.iter('Item') if it.get('class') == 'Model' and pname(it) == name]
print('found', len(models))
m = models[0]
def M(c):
    A = np.eye(4); A[:3,3] = c[:3]; A[:3,:3] = np.array(c[3:]).reshape(3,3); return A
def L(A):
    return [round(float(v),5) for v in list(A[:3,3]) + list(A[:3,:3].reshape(-1))]
items=[]; classes={}
def walk(it, parent, pc, pw):
    for ch in it.findall('Item'):
        c = ch.get('class'); n = pname(ch); classes[c] = classes.get(c,0)+1
        if c == 'MeshPart' or c == 'Part':
            w = cf(ch); items.append({'cf': L(M(w)), 'p': parent, 'c': c, 'size': vec(ch,'size'), 'n': n}); walk(ch, n, c, M(w))
        elif c == 'Bone':
            lc = M(cf(ch)); w = pw @ lc
            items.append({'cf': L(lc), 'p': parent, 'c': 'Bone', 'pc': pc, 'w': L(w), 'n': n}); walk(ch, n, 'Bone', w)
        else:
            if c in ('AnimationController','Animator','Humanoid','Attachment'): items.append({'p': parent, 'c': c, 'n': n})
            walk(ch, n, c, pw)
walk(m, name, 'Model', np.eye(4))
json.dump({'source': 'ARI offline dump of ServerStorage.Models.Creatures.'+name+' from main models/Creatures.rbxm (rojo build to XML), 4.12.2026. cf = Bone.CFrame (parent space), w = rest WorldCFrame by FK', 'items': items, 'model': name, 'classes': classes}, open(out,'w'), indent=0)
for i in items: print(i['c'], i['n'], 'parent', i['p'], i.get('size',''), [round(v,3) for v in i.get('w',i.get('cf',[]))[:3]])
