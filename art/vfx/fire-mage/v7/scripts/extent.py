import openvdb as vdb, numpy as np, sys
c=sys.argv[sys.argv.index("--")+1]
lo=np.array([1e9]*3); hi=-lo
for fr in range(1,61,5):
    g=vdb.read(rf"{c}/data/fluid_data_{fr:04d}.vdb","flame")
    (i0,j0,k0),(i1,j1,k1)=g.evalActiveVoxelBoundingBox()
    a=np.zeros((i1-i0+1,j1-j0+1,k1-k0+1),np.float32); g.copyToArray(a,ijk=(i0,j0,k0))
    idx=np.argwhere(a>0.05)
    if len(idx)==0: continue
    mn=idx.min(0)+[i0,j0,k0]; mx=idx.max(0)+[i0,j0,k0]
    lo=np.minimum(lo,mn); hi=np.maximum(hi,mx)
    print(fr,mn,mx)
print("ALL voxels",lo,hi, "transform", g.transform.indexToWorld((0,0,0)), g.transform.indexToWorld((1,1,1)))
