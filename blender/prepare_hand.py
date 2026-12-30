"""Extract only an open wrist + palm from Blender Studio Human Base Meshes
1.4.1 (CC0). Optional, the normal build reads the precomputed hand in rig/."""
import bpy, gzip, json, math
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent
archive=root.parent.parent/'.volley-tools/human-base-meshes-bundle-v1.4.1/human_base_meshes_bundle.blend'
with bpy.data.libraries.load(str(archive),link=False) as (_,dst):
    dst.objects=['GEO-body_male_realistic']
mesh=dst.objects[0].data
origin=Vector((.377,-.062,.884))
up=Vector((-.303,.330,.894)).normalized()
back=up.cross(Vector((1,0,0))).normalized()
right=back.cross(up)
mesh.calc_loop_triangles()
ids={}
vertices=[]
normals=[]
for i,vert in enumerate(mesh.vertices):
    d=vert.co-origin
    if vert.co.x<.304 or d.dot(up)>.020: continue
    ids[i]=len(ids)
    x=d.dot(right)+.0028
    y=d.dot(up)
    z=d.dot(back)
    # Keep the fingers gently splayed, with the resting thumb abducted.
    vertices.append(Vector((x*1.05,y*.947,z*.937)))
    normals.append(Vector([vert.normal.dot(a) for a in (right,up,back)]))
tris=[[ids[j] for j in tuple(tri.vertices)[::-1]] for tri in mesh.loop_triangles if all(j in ids for j in tri.vertices)]
rim=set()
neighbors=[[] for _ in vertices]
for edge in mesh.edges:
    a,b=edge.vertices
    if a in ids and b in ids:
        neighbors[ids[a]].append(ids[b]);neighbors[ids[b]].append(ids[a])
    elif a in ids:rim.add(ids[a])
    elif b in ids:rim.add(ids[b])
assert len(rim)==20 and len(vertices)==723
order=sorted(rim,key=lambda j:math.atan2(vertices[j].z,vertices[j].x))
assert all(order[j-1] in neighbors[k] for j,k in enumerate(order))
points=[]
for i,v in enumerate(vertices):
    avg=sum((vertices[j]-v for j in neighbors[i]),Vector())/len(neighbors[i])
    crease=min(1.,max(0.,avg.dot(normals[i])*620.)) if i not in rim else .0
    points.append([round(a,6) for a in (*v,crease)])
data=json.dumps(dict(points=points,triangles=tris,wrist=order),separators=(',',':')).encode()
(root/'rig'/'hand.json.gz').write_bytes(gzip.compress(data,mtime=0))
print('Wrist loop',len(order),'Hand topology',len(points),len(tris))
