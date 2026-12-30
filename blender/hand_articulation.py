"""Pose the existing hand topology in wrist space and bake editable shape keys.
Distances below are millimetres. The local +Y axis runs towards the fingertips,
+X is the back of the hand and +Z runs from the index to the little finger.
"""
from functools import lru_cache
from pathlib import Path
from math import atan2, sin, cos, radians, acos
import json, gzip
import numpy as np

HAND = json.loads(gzip.decompress((Path(__file__).parent / 'rig/hand.json.gz').read_bytes()))
P = np.asarray(HAND['points'])[:, :3] * [1000., -1000., 1000.]
# MCP, PIP, DIP and distal pad centres of the four rays in the rest mesh.
RAYS = np.array([
    [[6, 89,-32],[5,126,-43],[-1,147,-46],[-8,166,-47]],
    [[11,93,-11],[14,135,-17],[8,160,-18],[1,182,-20]],
    [[13,91,10],[14,130,9],[5,154,10],[-3,175,10]],
    [[10,85,29],[9,117,39],[7,136,47],[4,152,50]],
], dtype=float)
THUMB = np.array([[-14,30,-26],[-25,59,-51],[-31,80,-61],[-37,98,-72]],dtype=float)
FLEX = [[67,153,207],[70,159,214],[72,163,218],[73,159,211]]
CUP = [3.8, 1., -1.8,-6.]
STEPS = 6

def blend(a,b,value):
    v=np.clip((value-a)/(b-a),0.,1.)
    return v*v*(3.-2.*v)

def rx(t):
    return np.array([[1,0,0],[0,cos(t),-sin(t)],[0,sin(t),cos(t)]])

def ry(t):
    return np.array([[cos(t),0,sin(t)],[0,1,0],[-sin(t),0,cos(t)]])

def rz(t):
    return np.array([[cos(t),-sin(t),0],[sin(t),cos(t),0],[0,0,1]])

def aim(source, target, weight):
    a=source/np.linalg.norm(source)
    b=target/np.linalg.norm(target)
    axis=np.cross(a,b)
    axis/=max(1.e-9,np.linalg.norm(axis))
    x,y,z=axis
    skew=np.array([[0,-z,y],[z,0,-x],[-y,x,0]])
    t=acos(np.clip(np.dot(a,b),-1,1))*weight
    return np.eye(3)+sin(t)*skew+(1-cos(t))*(skew@skew)

def bend(pivots, rot, coord, bands):
    # Linear blend skinning between adjacent phalanges. Every transformed
    # segment starts at the end of the previous one, preserving bone lengths.
    current=pivots[0]
    q=P.copy()
    for i,m in enumerate(rot):
        pose=(P-pivots[i])@m.T+current
        current=current+m@(pivots[i+1]-pivots[i])
        q+=(pose-q)*blend(*bands[i],coord)[:,None]
    return q

def components(min_y):
    ids=set(np.flatnonzero(P[:,1]>min_y))
    neighbours=[set() for _ in P]
    for tri in HAND['triangles']:
        for i in tri:neighbours[i].update(tri)
    groups=[]
    while ids:
        group={ids.pop()}
        stack=list(group)
        while stack:
            for vertex in neighbours[stack.pop()] & ids:
                ids.remove(vertex)
                stack.append(vertex)
                group.add(vertex)
        groups.append(sorted(group))
    return sorted(groups,key=lambda g: P[g,2].mean())

@lru_cache(None)
def weights():
    x,y,z=P.T
    # Separate each fingertip by topology rather than by a planar cut.
    # The connected web and metacarpals share weights on their proximal side.
    fingers=components(112.)
    assert len(fingers)==4
    distances=z[:,None]-RAYS[:,0,2]-(y-91.)[:,None]*[-.26,-.10,0.,.22]
    w=np.exp(-.5*(distances/9.2)**2)
    w/=np.maximum(1.e-9,w.sum(axis=1,keepdims=True))
    for i,group in enumerate(fingers):
        w[group]=np.eye(4)[i]
    thumb=blend(25,55,y)*blend(3,-24,x)*blend(-18,-45,z)
    separate=components(66.)
    assert len(separate)==2
    thumb[separate[0]]=1.
    thumb[separate[1]]=0.
    # Diffuse opposition through the soft tissue between thumb and index.
    e=np.asarray(HAND['triangles'])[:,[0,1,2,0]]
    a,b=e[:,:3].ravel(),e[:,1:].ravel()
    zone=blend(11,23,y)*(1.-blend(70,88,y))*blend(2,-18,z)
    for _ in range(16):
        thumb+=(np.bincount(a,thumb[b],minlength=len(P))/np.maximum(1,np.bincount(a,minlength=len(P)))-thumb)*zone*.79
    return w,thumb

@lru_cache(None)
def pose(step):
    if not step:return P.copy()
    t=step/STEPS
    x,y,z=P.T
    w, thumb=weights()
    result=np.zeros_like(P)
    for finger, ray in enumerate(RAYS):
        rotations=[]
        for i,d in enumerate(np.diff(ray,axis=0)):
            # Remove the resting splay gradually. Each ray retains its width
            # and independent opposition throughout the closing arc.
            angle=atan2(d[2],d[1])
            curl=atan2(-d[0],np.linalg.norm(d[1:]))
            bend_by=radians(FLEX[finger][i])-curl
            rotations.append(ry(t*radians(CUP[finger]))@rx(angle*(1.-t))@rz(t*bend_by)@rx(-angle))
        bands=[(ray[0,1]-20.,ray[0,1]+11.),
               (ray[1,1]-12.,ray[1,1]+12.),
               (ray[2,1]-9.,ray[2,1]+9.)]
        result+=bend(ray,rotations,y,bands)*w[:,finger,None]
    # Opposition brings the thumb to the *outside* of the closed fingers.
    # Give the knuckle clearance early, then roll the distal pad across.
    opposed=[[-31,20,-11],[-4,21,14],[0,12,19]]
    rotations=[aim(src,dst,t) for src,dst in zip(np.diff(THUMB,axis=0),opposed)]
    arm=bend(THUMB,rotations,y,[(20.,47.),(50.,66.),(73.,88.)])
    clear=blend(.24,.67,t)*(1.-blend(.69,1.,t))
    arm[:,0]-=(17.*clear+8.*t)*blend(33.,87.,y)
    arm[:,2]-=8.*clear*blend(29.,82.,y)
    return relax(result+(arm-result)*thumb[:,None])

# Ease the inner surface of a bending joint and prevent collapsed triangles
# where the thumb web turns back on the palm. The wrist is pinned in place.
@lru_cache(None)
def edge_data():
    edges=np.asarray(sorted({tuple(sorted(e)) for i,j,k in HAND['triangles'] for e in ((i,j),(j,k),(k,i))}))
    a,b=edges.T
    lengths=np.linalg.norm(P[a]-P[b],axis=1)
    weights=1./np.bincount(edges.ravel(),minlength=len(P))
    return a,b,lengths,(weights*blend(35.,58.,P[:,1]))[:,None]

def relax(pos):
    a,b,rest,weight=edge_data()
    for iteration in range(52):
        v=pos[a]-pos[b]
        d=np.maximum(np.linalg.norm(v,axis=1),1.e-6)
        err=(np.clip(d,rest*.69,rest*1.30)/d-1.)[:,None]*v
        impulse=np.stack([np.bincount(a,vv,minlength=len(P))-np.bincount(b,vv,minlength=len(P)) for vv in err.T],axis=1)
        pos+=weight*impulse
    return pos

def update_keys(obj, parts, rest):
    from mathutils import Vector
    keys=obj.data.shape_keys.key_blocks
    ids={k:np.flatnonzero(np.asarray(parts)==k) for k in (5,8)}
    for group in ids.values():assert len(group)==len(P)
    for step in range(1,STEPS+1):
        name='Grip %d'%step
        key=keys.get(name) or obj.shape_key_add(name=name,from_mix=False)
        for k,indices in ids.items():
            positions=pose(step)*[(-.001 if k==5 else .001),-.001,.001]
            for j,p in zip(indices,positions):
                key.data[int(j)].co=rest[k]@Vector(p)

