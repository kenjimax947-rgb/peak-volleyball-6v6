"""Sculpt the roster, export local meshes and optionally build a poseable .blend."""
import sys,json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from portrait import *
from pack import export_heads

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.name='农林 • 球员动作'
palette=json.loads((RIG/'palette.json').read_text())
if '--detailed' in sys.argv:
    palette.extend([0xe8b189,0xc68a69,0xda9d72,0xe9b68e,0xc38960,0xe1a580,
                    0xd59471,0xe5ac7d,0xa36546,0xe8b189,0xbe815e,0xd5946e])
library=bpy.data.collections.new('其他球员 • 头模库')
scene.collection.children.link(library)
library.hide_render=True
library.hide_viewport=False
people={}
for i,skin in enumerate(palette):
    group=bpy.data.collections.new('农林 %02d 号'%[7,12,3,9][i] if i<4 else 'Roster %02d'%i)
    (scene.collection if i<4 else library).children.link(group)
    parts=sculpt(i,skin,group)
    if '--detailed' in sys.argv:
        # Evaluate before binding Blink so the finer surface retains the
        # original lid displacement, jaw weights and baked occlusion.
        face=next(o for o in parts if o['region']==FACE)
        subdivision=face.modifiers.new('Portrait finish','SUBSURF')
        subdivision.levels=1
        bpy.context.view_layer.update()
        evaluated=face.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh=bpy.data.meshes.new_from_object(evaluated,preserve_all_data_layers=True,
                                            depsgraph=bpy.context.evaluated_depsgraph_get())
        assert len(mesh.vertices)>9000 and mesh.attributes.get('Jaw')
        face.modifiers.clear()
        face.data=mesh
        face['skin_srgb']=skin
        print('Portrait',i,len(mesh.vertices),flush=True)
    # Keep all meshes, including frames and irises, on the same socket.
    if '--godot-only' in sys.argv:
        for part in parts:
            for v in part.data.vertices:
                v.co.x*=1.012
                v.co.z-=.0137
            part.data.update()
    people[i]=(group,parts)
    if i>=4:
        root=bpy.data.objects.new('Local head %02d'%i,None)
        group.objects.link(root)
        root.location=((i%5-2)*.32,.68,(i//5)*.37)
        root.empty_display_size=.035
        for ob in parts:ob.parent=root
library.hide_viewport=True
if '--heads' not in sys.argv:
    from studio import assemble
    assemble(people)
if '--godot-only' not in sys.argv and '--detailed' not in sys.argv:export_heads()
