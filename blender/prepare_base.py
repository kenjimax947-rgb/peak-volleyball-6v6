"""Optional one-time import of Blender Studio's CC0 Human Base Meshes v1.4.1."""
import bpy, gzip, json
from pathlib import Path
here=Path(__file__).resolve().parent
base=here.parent.parent/'.volley-tools/human-base-meshes-bundle-v1.4.1/human_base_meshes_bundle.blend'
with bpy.data.libraries.load(str(base),link=False) as (_,dst):
    dst.objects=['GEO-head_animation_realistic']
mesh=dst.objects[0].data
fs=mesh.attributes['.sculpt_face_set'].data
assert len(mesh.vertices)==3242 and len(fs)==3234
# Preserve the original IDs for the orbital and lip guides. No modifiers,
# cameras, materials or executable content are carried into the project.
points=[[round(n*1000,3) for n in v.co] for v in mesh.vertices]
faces=[[int(fs[p.index].value),*p.vertices] for p in mesh.polygons if fs[p.index].value not in (35,36)]
with (here/'neutral-head.json.gz').open('wb') as out:
    out.write(gzip.compress(json.dumps([points,faces],separators=(',',':')).encode(),mtime=0))
print(len(points),len(faces),'base mesh prepared')
