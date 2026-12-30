"""Diagnostic turntable still. Example: --python blender/proof.py -- 0 3 2 1"""
from pathlib import Path
import sys, json, os
sys.path.insert(0,str(Path(__file__).resolve().parent))
from portrait import *
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.samples=int(os.getenv('PROOF_SAMPLES',6))
s.cycles.use_denoising=True
s.cycles.max_bounces=3
s.cycles.use_adaptive_sampling=True
s.cycles.device='CPU'
s.world=bpy.data.worlds.new("Blue grey")
s.world.use_nodes=True
s.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.31,.38,.51,1)
s.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.50
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.view_settings.exposure=0
s.render.image_settings.file_format='PNG'
s.render.resolution_percentage=100
s.render.filepath=str(TOOLS/'head-proof.png')
def key(loc,power,size,tint):
    light=bpy.data.lights.new('Light','AREA')
    light.energy=power
    light.shape='DISK'
    light.size=size;light.color=tint
    obj=bpy.data.objects.new('Light',light);s.collection.objects.link(obj)
    obj.location=loc
    obj.rotation_euler=(Vector((0,0,.03))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
key((-1.15,-1.45,1.84),122,1.1,(1,.91,.85))
key((1.15,-1.2,.69),56,.84,(.78,.88,1))
key((.28,.73,1.05),89,.85,(.63,.78,1))
cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera'));s.collection.objects.link(cam)
s.camera=cam;cam.data.type='ORTHO'
cam.location=(0,-2,.061)
cam.rotation_euler=(pi/2,0,0)
ids=list(map(int,sys.argv[sys.argv.index('--')+1:])) if '--' in sys.argv else [0,3,2,1]
pal=json.loads((RIG/'palette.json').read_text())
for k,i in enumerate(ids):
    col=bpy.data.collections.new('Player '+str(i));s.collection.children.link(col)
    objs=sculpt(i,pal[i],col)
    for obj in objs:
        if os.getenv("BARE") and obj["region"] in (HAIR,CAP,RIM): obj.hide_render=True
        obj.location.x=(k-(len(ids)-1)/2)*.287
        obj.rotation_euler.z=float(os.getenv('ANGLE',0))
    print('Sculpt',i,'verts',sum(len(ob.data.vertices) for ob in objs),'triangles',sum(len(ob.data.loop_triangles) for ob in objs),flush=True)
px=int(os.getenv('SIZE',400))
s.render.resolution_x=px*len(ids)
s.render.resolution_y=int(px*1.09)
cam.data.ortho_scale=.287*max(len(ids),1.09)
bpy.ops.render.render(write_still=True)
