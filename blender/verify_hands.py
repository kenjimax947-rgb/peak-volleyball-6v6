"""Validate the Blender hand atlas with Python 3 and NumPy. No writes.
Test surface intersections at each key and during interpolation as rendered.
"""
from pathlib import Path
import struct
import numpy as np
from hand_articulation import HAND,P,STEPS

faces=np.array(HAND['triangles'])
edges=np.array(list({tuple(sorted(q)) for a,b,c in HAND['triangles'] for q in [(a,b),(b,c),(a,c)]}))
def pairs(v):
  arm=v[edges]
  tri=v[faces]
  high=tri.max(1)
  low=tri.min(1)
  a=arm.max(1)
  b=arm.min(1)
  mask=(a[:,0,None]>=low[None,:,0])&(b[:,0,None]<=high[None,:,0])&(a[:,1,None]>=low[None,:,1])&(b[:,1,None]<=high[None,:,1])&(a[:,2,None]>=low[None,:,2])&(b[:,2,None]<=high[None,:,2])
  e,f=np.nonzero(mask)
  valid=~(edges[e,:,None]==faces[f,None,:]).any(axis=(1,2))
  e=e[valid];f=f[valid]
  direction=arm[e,1]-arm[e,0]
  ab=tri[f,1]-tri[f,0]
  ac=tri[f,2]-tri[f,0]
  dot=lambda a,b:(a*b).sum(1)
  h=np.cross(direction,ac)
  det=dot(ab,h)
  safe=np.where(np.abs(det)>1e-9, det, np.nan)
  off=arm[e,0]-tri[f,0]
  u=dot(off,h)/safe
  q=np.cross(off,ab)
  w=dot(direction,q)/safe
  t=dot(ac,q)/safe
  hit=(u>=0)&(w>=0)&(u+w<=1.)&(t>=0)&(t<=1.)
  return edges[e[hit]], faces[f[hit]]

def main():
    assets=Path(__file__).resolve().parents[1]/'godot'/'assets'
    stream=(assets/'grip.vbr').read_bytes()
    signature,w,h,count=struct.unpack_from('<4sIII',stream)
    if (signature,w,h,count)!=(b'HND1',2*len(P),56,26):
        raise ValueError('unexpected grip dimensions')
    table=np.frombuffer(stream,dtype='<f2',offset=16+count).reshape(h,w,4).astype(float)
    if not np.isfinite(table).all():
        raise ValueError('non-finite atlas data')
    checked=0
    spans=set()
    for row in sorted(set(stream[16:16+count])):
        if row%14 or row+14>h:raise ValueError('invalid key offset')
        for side in range(2):
            block=table[row:row+14:2,side*len(P):(side+1)*len(P),:3]
            keys=P+block*[-1000 if side==0 else 1000,-1000,1000]
            if not np.array_equal(keys[0],P):raise ValueError('the rest hand moved')
            for frame in range(STEPS):
                for n in range(11):
                    fraction=n/10.
                    v=keys[frame]+(keys[frame+1]-keys[frame])*fraction
                    penetrating,_=pairs(v)
                    if len(penetrating):
                        raise ValueError('self-intersection body %d hand %d transition %.2f'%(row//14,side,frame+fraction))
                    checked+=1
            spans.add((row,side))
    if len(spans)!=8:raise ValueError('missing hand')
    print('Checked',checked,'interpolated hand meshes, 4 bodies, 2 sides, no nonadjacent surface intersections.')

if __name__=='__main__':
    main()

