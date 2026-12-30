"""Re-export the editable head parts from the Blender scene to the game.
VBA2, little endian: u16 count then id, vertex count and triangle count (u16).
Vertex data: three 1/100 mm shorts, sRGB, region, two signed shape params.
Triangle indices are local to a player. Bones/cloth are assigned in the game.
"""
from pathlib import Path
import sys, struct, hashlib
sys.path.insert(0,str(Path(__file__).resolve().parent))
from mesh_tools import *

def export_heads():
    buf=bytearray(b'VBA2')
    objects=[o for o in bpy.context.scene.objects if o.type=='MESH' and 'region' in o]
    groups=sorted({int(o['player_id']) for o in objects})
    if groups!=list(range(14)): raise ValueError('Expected one portrait for each player and libero')
    buf.extend(struct.pack('<H',len(groups)))
    for i in groups:
        vertices=[]; triangles=[]
        for ob in sorted((o for o in objects if o['player_id']==i),key=lambda o:(o['region'],o.name)):
            region=int(ob['region']);m=ob.data
            paint=m.color_attributes['Paint'].data
            u=m.attributes['ParamU'].data;v=m.attributes['ParamV'].data
            m.calc_loop_triangles()
            start=len(vertices)
            # Parts are parented to a common local-space empty; armature pose,
            # shape-key animation and the studio layout never enter the pack.
            for k,p in enumerate(m.vertices):
                x,y,z=ob.matrix_basis @ p.co
                col=[round(255*clamp(c)) for c in paint[k].color_srgb[:3]]
                scale=127 if region==HAIR else 10
                param=[round(clamp(c*scale,-127,127)) for c in (u[k].value,v[k].value)]
                vertices.append(struct.pack('<hhhBBBBbb',round(-x*100000),round(z*100000),round(y*100000),
                                            *col,region,*param))
            for tri in m.loop_triangles:
                triangles.append(struct.pack('<3H',*(start+a for a in tri.vertices)))
        buf.extend(struct.pack('<3H',i,len(vertices),len(triangles)))
        buf.extend(b''.join(vertices))
        buf.extend(b''.join(triangles))
        print('Roster',i,'vertices',len(vertices),'triangles',len(triangles),flush=True)
    ASSETS.mkdir(exist_ok=True)
    (ASSETS/'portraits.vbm').write_bytes(buf)
    print('Packed',len(buf),'bytes',hashlib.sha256(buf).hexdigest()[:16],flush=True)

if __name__=='__main__': export_heads()
