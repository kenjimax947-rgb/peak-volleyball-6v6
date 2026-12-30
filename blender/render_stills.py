"""From the game folder run Blender -b blender/农林队典藏.blend -P blender/render_stills.py.
Pass -- --proof for smaller lighting previews. No edits are saved to the rig.
"""
from pathlib import Path
from math import radians
import sys
import bpy
from mathutils import Vector

project = Path(__file__).resolve().parents[1]
proof = "--proof" in sys.argv
out = project.parent / ".volley-tools" / "stills" if proof else project
scene = bpy.context.scene
if Path(bpy.data.filepath).stem not in ('农林队典藏','农林队星程','农林队写实','农林队精模','农林队'):
    raise RuntimeError("Open 农林队典藏.blend first")
if Path(bpy.data.filepath).stem=='农林队典藏':
    out=project/'frames'/('proof32' if proof else 'cycles32')
elif Path(bpy.data.filepath).stem=='农林队星程':
    out=project/'frames'/('proof31' if proof else 'cycles31')
elif Path(bpy.data.filepath).stem=='农林队写实':
    out=project/'frames'/('proof30' if proof else 'cycles30')
if '--output-dir' in sys.argv:
    out=Path(sys.argv[sys.argv.index('--output-dir')+1])
out.mkdir(parents=True,exist_ok=True)

scene.render.engine = "CYCLES"
scene.cycles.samples = 5 if proof else 36
scene.cycles.use_denoising = True
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.013
scene.cycles.max_bounces = 4
scene.render.resolution_percentage = 50 if proof else 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.render.film_transparent = False
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = -0.24
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.18
actors = sorted((o for o in scene.objects if o.type == "ARMATURE"),
                key=lambda o: o.location.x)
assert len(actors) == 4


def point(name, xyz, target):
    obj = bpy.data.objects[name]
    obj.location = xyz
    obj.rotation_euler = (Vector(target) - Vector(xyz)).to_track_quat("-Z", "Y").to_euler()
    return obj


def light(name, xyz, watts, diameter, rgb):
    data = point(name, xyz, (0, 0, 1.54)).data
    data.energy = watts
    data.size = diameter
    data.color = rgb


light("Key", (-2.45, -3.55, 3.85), 465, 2.60, (1.0, 0.87, 0.76))
light("Fill", (2.55, -2.3, 2.1), 147, 2.50, (0.80, 0.91, 1.0))
light("Edge", (0.5, 1.08, 3.91), 465, 2.55, (0.48, 0.77, 1.0))


def take(camera, frame, width, height, size, level, tilt, spacing, yaw, name):
    scene.frame_set(frame)
    for i, actor in enumerate(actors):
        actor.location.x = (i - 1.5) * spacing
        actor.rotation_euler.z = radians(yaw[i])
    scene.camera = point(camera, (0, -6, level + tilt), (0, 0, level))
    scene.camera.data.ortho_scale = size
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.filepath = str(out / ((camera if proof else name) + ".png"))
    bpy.ops.render.render(write_still=True)


take("Portrait", 1, 3000, 800, 3.62, 1.51, 0.12, 0.89,
     (20, 8, -10, -19), "球员特写")
take("Action", 28, 2560, 1440, 5.90, 1.48, 0.48, 1.19,
     (30, 14, -14, -30), "球员动作")
