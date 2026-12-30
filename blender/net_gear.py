"""Build one right-hand volleyball standard. Run with Blender 4.5 -b -P net_gear.py.
The net is at local -X. Rotate the other instance 180 degrees around world up.
All lengths are metres. The source is part-separated, the game gets two surfaces.
"""
from pathlib import Path
from math import sin, cos, pi, tau
import bpy
from mathutils import Vector

root = Path(__file__).resolve().parents[1]
out = root / "godot/assets/net_gear"
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
bpy.context.preferences.filepaths.save_version = 0

navy, indigo, blue = '0b2343', '103b83', '1262ca'
cyan, sky, ivory = '39e6eb', '289bec', 'f6fcff'
rubber, steel, chrome, cord = '192639', '637e99', 'c1d9e6', 'd1e8f4'

def surface(name, roughness, metal):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Metallic'].default_value = metal
    tint = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    tint.layer_name = 'Tint'
    tint.location = (-320, 220)
    mat.node_tree.links.new(tint.outputs[0], bsdf.inputs['Base Color'])
    return mat

cloth = surface('Vinyl and webbing', .57, 0)
alloy = surface('Satin anodised hardware', .34, .36)
vertices, faces, tints, smoothing = [], [], [], []

def ring(points):
    start = len(vertices)
    vertices.extend(points)
    return list(range(start, len(vertices)))

def face(indices, tint, smooth=False):
    faces.append(indices)
    tints.append(tint)
    smoothing.append(smooth)

def join(a, b, tint, closed=True):
    for i in range(len(a) if closed else len(a)-1):
        j = (i+1) % len(a)
        face([a[i], a[j], b[j], b[i]], tint, True)

def finish(name, material=cloth):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(material)
    attr = mesh.color_attributes.new(name='Tint', type='BYTE_COLOR', domain='CORNER')
    for poly, tint, smooth in zip(mesh.polygons, tints, smoothing):
        poly.use_smooth = smooth
        color = [v/255 for v in bytes.fromhex(tint)] + [1.]
        for index in poly.loop_indices:
            attr.data[index].color_srgb = color
    mesh.update()
    assert not mesh.validate(), name
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    for data in [vertices, faces, tints, smoothing]:
        data.clear()

def lathe(profile, tint, n=40):
    prev = None
    for h, r in profile:
        line = ring([(r*cos(tau*i/n), r*sin(tau*i/n), h) for i in range(n)])
        if prev is not None:
            join(prev, line, tint)
        else:
            face(line[::-1], tint)
        prev = line
    face(prev, tint)

def band(low, high, radius, tint, bevel=.002):
    lathe([(low, radius-bevel), (low+bevel,radius), (high-bevel,radius),
           (high,radius-bevel)], tint)

def rod(start, end, radius, tint, n=10):
    start, end = Vector(start), Vector(end)
    w = (end-start).normalized()
    u = w.orthogonal().normalized()
    v = w.cross(u)
    cross = [(u*cos(tau*i/n)+v*sin(tau*i/n))*radius for i in range(n)]
    a, b = [ring([pt+ofs for ofs in cross]) for pt in (start, end)]
    join(a,b,tint)
    face(a[::-1], tint)
    face(b,tint)

def eye(x, y, z, radius, width, tint):
    rings = []
    for i in range(16):
        u = Vector((cos(tau*i/16),0,sin(tau*i/16)))
        rings.append(ring([Vector((x,y,z))+u*(radius+width*cos(tau*j/8)) +
                           Vector((0,-width*sin(tau*j/8),0)) for j in range(8)]))
    for i in range(16):
        join(rings[i-1], rings[i], tint)

def wrap(angle, low, hi, tint, r=.1093, count=10):
    # Each tuple is angle from centre, bottom, top of the printed motif.
    rows = [[], []]
    for i in range(count+1):
        t = i/count
        theta, bottom, top = [a*(1-t)+b*t for a,b in zip(low, hi)]
        for row, z in zip(rows, [bottom, top]):
            row.append((r*cos(angle+theta), r*sin(angle+theta), z))
    join(ring(rows[0]),ring(rows[1]),tint,False)

# Recessed socket, zip-on pad with rolled ends and double welded seams.
band(.001,.035,.107,rubber,.006)
lathe([(.029,.089),(.035,.101),(.046,.107),(.057,.108),
       (.356,.108),(.367,.106),(.37,.103)],navy)
lathe([(.368,.102),(.373,.108),(.39,.108),(2.088,.108),
       (2.096,.105),(2.101,.099)],blue)
lathe([(2.098,.101),(2.106,.108),(2.2,.108),(2.232,.106),
       (2.25,.098),(2.258,.085),(2.26,.055)],indigo)
for h in (.093,.34,2.12,2.192):
    band(h,h+.009,.109,cyan)
for h in (.36,2.092):
    band(h,h+.014,.109,navy)
finish('01 • Wrapped impact pad')

for side in (0,pi):
    wrap(side,(-.46,.385,2.089),(.46,.385,2.089),indigo,.1087)
    for t in (-.46,.46):
        rod((.108*cos(side+t),.108*sin(side+t),.383),
            (.108*cos(side+t),.108*sin(side+t),2.086),.0016,sky,6)
# Offset closure strip faces away from court.
wrap(0,(-.11,.388,2.087),(.11,.388,2.087),navy,.109)
for h in (.52,1.11,1.87):
    wrap(0,(-.35,h,h+.035),(.35,h,h+.035),rubber,.110)
    wrap(0,(-.15,h+.004,h+.031),(.15,h+.004,h+.031),steel,.111)
finish('02 • Piping and fastening tabs')

for side in (-pi/2,pi/2):
    # Double peak badge and racing stripe, mirrored for either baseline.
    for offset, tint in [(0,ivory),(-.068,cyan)]:
        wrap(side,(-.64,1.304+offset,1.343+offset),(0,1.418+offset,1.457+offset),tint)
        wrap(side,(0,1.418+offset,1.457+offset),(.64,1.304+offset,1.343+offset),tint)
    for t in (-.21,0,.21):
        wrap(side,(t-.055,1.152,1.190),(t+.055,1.152,1.190),ivory,count=2)
    for j in range(3):
        z = .475+.069*j
        wrap(side,(-1.107,z,z+.035),(1.107,z+.217,z+.252),[indigo,sky,cyan][j],count=20)
    for j in range(2):
        z = 1.805+.086*j
        wrap(side,(-1.107,z,z+.024),(1.107,z+.164,z+.188),[sky,cyan][j],count=20)
finish('03 • Summit insignia and wraparound print')

# Telescoping shaft, locking collars and height marks.
band(2.25,2.592,.05,steel,.004)
for h in (2.26,2.366,2.43,2.55):
    band(h,h+.019,.056,chrome,.003)
for s in (-1,1):
    for i in range(7):
        z = 2.281 + .011*i
        wrap(s*pi/2,(-.18,z,z+.002),(.18 if i%3==0 else 0,z,z+.002),ivory,.0504,4)
    for z in (2.269,2.439,2.56):
        rod((0,.055*s,z),(0,.064*s,z),.009,rubber,12)
        rod((0,.064*s,z),(0,.067*s,z),.006,chrome,6)
finish('04 • Indexed mast and locking collars',alloy)
lathe([(2.579,.051),(2.585,.056),(2.604,.056),(2.615,.047),(2.62,.036)],rubber)
band(2.584,2.59,.057,cyan,.001)
finish('05 • Safety cap')

# Cable drum and retaining cheek plates.
rod((-.027,0,2.402),(.062,0,2.402),.035,rubber,16)
for s in (-1,1):
    rod((.055,.011*s,2.402),(.055,.022*s,2.402),.034,steel,24)
    rod((.055,.022*s,2.402),(.055,.029*s,2.402),.014,chrome,16)
    rod((.055,.029*s,2.402),(.055,.034*s,2.402),.009,rubber,6)
rod((.055,-.011,2.402),(.055,.011,2.402),.024,chrome,20)
for z in (1.455,1.77,2.083,2.395):
    x = -.061 if z>2.3 else -.108
    rod((x+.015,0,z),(x-.004,0,z),.015,steel,12)
    eye(x-.012,0,z,.011,.0035,chrome)
    for s in (-1,1):
        eye(-.205,.008*s,z,.007,.0025,steel)
finish('06 • Tension drum, anchor eyes and ferrules',alloy)

for z in (1.455,1.77,2.083,2.395):
    x = -.073 if z>2.3 else -.120
    for s in (-1,1):
        rod((-.205,.009*s,z),(x,.004*s,z),.0038,cord,8)
    rod((x-.031,0,z),(x-.013,0,z),.008,navy)
    for d in (.015,.021,.027):
        rod((x-d-.002,0,z),(x-d,0,z),.0085,sky)
rod((-.205,0,2.424),(.055,0,2.424),.0045,cord)
finish('07 • Doubled lacing and top cable')

# Save editable groups, then batch into one GLB mesh for both instances.
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = scene.objects[0]
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        area.spaces.active.shading.color_type = 'VERTEX'
        area.spaces.active.region_3d.view_location = (0,0,1.31)
        area.spaces.active.region_3d.view_distance = 4.0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender/网柱.blend'))
bpy.ops.object.join()
obj = bpy.context.object
obj.name = 'Volleyball standard'
assert abs(obj.dimensions.z-2.619)<.0001
assert abs(min(v.co.x for v in obj.data.vertices)+.2145)<.0001
obj.data.calc_loop_triangles()
print('Game triangles', len(obj.data.loop_triangles))
bpy.ops.export_scene.gltf(filepath=str(out/'post.glb'), export_format='GLB',
                          export_vertex_color='ACTIVE', export_yup=True,
                          export_animations=False, export_texcoords=False)
