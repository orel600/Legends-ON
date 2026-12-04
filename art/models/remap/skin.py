import struct, sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbxm
def u32(b,i): return struct.unpack('<I',b[i:i+4])[0]
def deint(b,n):  # interleaved big-endian zigzag int32
    out=[]
    for k in range(n):
        v=(b[k]<<24)|(b[n+k]<<16)|(b[2*n+k]<<8)|b[3*n+k]
        out.append((v>>1)^-(v&1))
    return out
def ids(b,n):
    d=deint(b,n); r=[];a=0
    for x in d: a+=x; r.append(a)
    return r
path=sys.argv[1]; out=sys.argv[2] if len(sys.argv)>2 else None
h,ch=rbxm.read(path)
cls={}; inst={}
for name,b in ch:
    if name==b'INST':
        cid=u32(b,0); cn,i=rbxm.rstr(b,4); i+=1; n=u32(b,i); i+=4
        cls[cid]=(cn.decode(),ids(b[i:i+4*n],n))
names={}; parent={}
for name,b in ch:
    if name==b'PROP':
        cid=u32(b,0); pn,i=rbxm.rstr(b,4)
        if pn==b'Name':
            i+=1
            for r in cls[cid][1]:
                s,i=rbxm.rstr(b,i); names[r]=s.decode()
    if name==b'PRNT':
        n=u32(b,1); a=ids(b[5:5+4*n],n); p=ids(b[5+4*n:5+8*n],n)
        parent.update(zip(a,p))
def top(r):
    while parent.get(parent.get(r,-1),-1)!=-1: r=parent[r]
    return names.get(r)
changed=0
for idx,(name,b) in enumerate(ch):
    if name==b'PROP':
        cid=u32(b,0); pn,i=rbxm.rstr(b,4)
        if cls[cid][0]=='MeshPart' and pn==b'HasSkinnedMesh':
            assert b[i]==2
            bb=bytearray(b)
            for k,r in enumerate(cls[cid][1]):
                t=top(r); v=bb[i+1+k]
                print(t, names[r], v)
                if t and t.endswith('Rig') and v==0 and out: bb[i+1+k]=1; changed+=1
            ch[idx][1]=bytes(bb)
if out: rbxm.write(out,h,ch); print('changed',changed)
# add a HasSkinnedMesh chunk if the file has none
if out and not any(n==b'PROP' and rbxm.rstr(b,4)[0]==b'HasSkinnedMesh' for n,b in ch):
    for cid,(cn,refs) in cls.items():
        if cn!='MeshPart': continue
        vals=bytes(1 if (top(r) or '').endswith('Rig') else 0 for r in refs)
        for r,v in zip(refs,vals): print(top(r), names[r], v)
        body=struct.pack('<I',cid)+struct.pack('<I',14)+b'HasSkinnedMesh'+b'\x02'+vals
        k=[i for i,(n,_) in enumerate(ch) if n==b'PRNT'][0]
        ch.insert(k,[b'PROP',body])
    rbxm.write(out,h,ch); print('added')
