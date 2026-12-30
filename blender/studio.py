"""Rebuild an editable animated line-up from the game's local capture.
The rig is in metres. All head parts retain their original local coordinates,
so pack.py works the same at any frame of the Blender scene.
"""
import json, gzip
import os
from math import sin, cos
from pathlib import Path
import bpy
from mathutils import Matrix, Vector
from mesh_tools import RIG, PROJECT, FACE, LASH, paint, select, mkm, smooth
from athletic_body import Kit
import hand_articulation

C = Matrix(((-1,0,0,0), (0,0,1,0), (0,1,0,0), (0,0,0,1)))
BONES = (
    'Pelvis','Spine','Head',
    'UpperArm.L','Forearm.L','Hand.L','UpperArm.R','Forearm.R','Hand.R',
    'Thigh.L','Shin.L','Foot.L','Thigh.R','Shin.R','Foot.R',
)
PARENTS = (-1,0,1,1,3,4,1,6,7,0,9,10,0,12,13)
LENGTHS = (.11,.54,.15,.313,.287,.15,.313,.287,.15,.445,.426,.175,.445,.426,.175)


def matrix(flat):
    # The source matrices are column-major in a Y-up coordinate system.
    return C @ Matrix([flat[i:i+4] for i in range(0,16,4)]).transposed()


def link(coll,name,data=None):
    obj=bpy.data.objects.new(name,data)
    coll.objects.link(obj)
    return obj


def make_rig(coll,name,rest,frames,moves):
    arm=bpy.data.armatures.new(name)
    rig=link(coll,name,arm)
    arm.display_type='STICK'
    select(rig)
    bpy.ops.object.mode_set(mode='EDIT')
    for i,key in enumerate(BONES):
        bone=arm.edit_bones.new(key)
        bone.head=rest[i].translation
        axis=(0,1,0) if i in (1,2) else (0,0,-1) if i in (11,14) else (0,-1,0)
        rot=rest[i].to_3x3()
        bone.tail=bone.head+(rot @ Vector(axis)).normalized()*LENGTHS[i]
        bone.align_roll(rot @ Vector((0,1,0) if i in (11,14) else (0,0,1)))
        if PARENTS[i]>=0:
            bone.parent=arm.edit_bones[BONES[PARENTS[i]]]
            # Finger stretch or a long torso must not shear a child joint.
            bone.inherit_scale='NONE'
    bpy.ops.object.mode_set(mode='OBJECT')
    bind=[arm.bones[k].matrix_local.copy() for k in BONES]
    offsets=[m.inverted() @ b for m,b in zip(rest,bind)]
    previous={}
    from serve_recovery import polish
    capture=[[matrix(f) for f in frame['m']] for frame in frames]
    polish(moves,capture)
    for t,frame in enumerate(capture,1):
        pose=[f @ offset for f,offset in zip(frame,offsets)]
        for i,key in enumerate(BONES):
            pb=rig.pose.bones[key]
            parent=PARENTS[i]
            kwargs={} if parent<0 else dict(parent_matrix=pose[parent],parent_matrix_local=bind[parent])
            local=pb.bone.convert_local_to_pose(pose[i],bind[i],invert=True,**kwargs)
            loc,q,sc=local.decompose()
            if key in previous and previous[key].dot(q)<0:q.negate()
            previous[key]=q.copy()
            pb.location=loc
            pb.rotation_quaternion=q
            pb.scale=sc
            for prop in ('location','rotation_quaternion','scale'):
                pb.keyframe_insert(data_path=prop,frame=t,group=key)
    rig.animation_data.action.name=name+' • Rally'
    return rig


def key_shape(key,values):
    for t,val in enumerate(values,1):
        key.value=val
        key.keyframe_insert(data_path='value',frame=t)


def attach_heads(coll,rig,parts,rest,frames):
    # A Blender bone child inherits the tail, but the captured pivot is at
    # the base of the skull. Convert once, leaving editable parts at identity.
    socket=link(coll,rig.name+' • Head socket')
    socket.empty_display_size=.026
    socket.parent=rig
    socket.parent_type='BONE'
    socket.parent_bone='Head'
    bone=rig.data.bones['Head']
    socket.matrix_basis=(bone.matrix_local @ Matrix.Translation((0,bone.length,0))).inverted() @ rest[2] @ C
    for ob in parts:
        ob.parent=socket
        if ob['region'] not in (FACE,LASH):continue
        ob.shape_key_add(name='Basis')
        key=ob.shape_key_add(name='Blink')
        u,v=(ob.data.attributes[k].data for k in ('ParamU','ParamV'))
        for j,p in enumerate(key.data):
            p.co.z+=u[j].value*.001
            p.co.y+=v[j].value*.001
        key_shape(key,[f['blink'] for f in frames])


def kit(number):
    mat=mkm('农林 %02d • 球衣'%number,.62,.20,ink=(.04,.22,.78))
    tree=mat.node_tree
    texture=tree.nodes.new('ShaderNodeTexImage')
    texture.location=(-420,275)
    texture.image=bpy.data.images.load(str(RIG/('kit-%d.png'%number)))
    texture.image.pack()
    texture.image.filepath='//kit-%d.png'%number
    texture.extension='EXTEND'
    tree.links.new(texture.outputs['Color'],tree.nodes['Principled BSDF'].inputs['Base Color'])
    return mat


def body(coll,rig,source,rest):
    data,local,blends=Kit(source,rest).build()
    number=source['number']
    indices=data['index']
    faces=[indices[i:i+3] for i in range(0,len(indices),3)]
    ids=data['bones']
    verts=[rest[k] @ p for k,p in zip(ids,local)]
    mesh=bpy.data.meshes.new('Player %02d'%number)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=link(coll,'农林 %02d • 运动装备'%number,mesh)
    obj.parent=rig
    common='ZAFU / Athletic gear'
    mesh.materials.append(bpy.data.materials.get(common) or mkm(common,.52,.18))
    mesh.materials.append(kit(number))
    paint(mesh,[[255*c for c in data['color'][j:j+3]] for j in range(0,len(verts)*3,3)])
    uv=mesh.uv_layers.new(name='Kit')
    for loop in mesh.loops:
        idx=2*loop.vertex_index
        uv.data[loop.index].uv=data['uv'][idx:idx+2]
    for p in mesh.polygons:
        p.use_smooth=True
        p.material_index=int(data['tex'][p.vertices[0]]==1)
    # Preserve smooth shading across the UV wrap without joining split islands.
    normals=[v.normal.copy() for v in mesh.vertices]
    for a,b in zip(data['seams'][::2],data['seams'][1::2]):
        normals[a]=normals[b]=(normals[a]+normals[b]).normalized()
    mesh.normals_split_custom_set_from_vertices(normals)
    for i,k in enumerate(BONES):
        group=obj.vertex_groups.new(name=k)
        group.add([j for j,b in enumerate(ids) if b==i],1,'REPLACE')
    for j,(second,weight) in blends.items():
        obj.vertex_groups[BONES[ids[j]]].add([j],1-weight,'REPLACE')
        obj.vertex_groups[BONES[second]].add([j],weight,'REPLACE')
    obj.modifiers.new('Rally rig','ARMATURE').object=rig
    # Store the rebuilt topology on the editable mesh. The exporter reads
    # the actual Blender armature groups, not legacy captured vertex IDs.
    for name,kind,values in [('Part','INT',ids),('Surface','INT',data['tex']),
                              ('PrintU','FLOAT',data['uv'][::2]),('PrintV','FLOAT',data['uv'][1::2])]:
        attr=mesh.attributes.new(name,kind,'POINT')
        attr.data.foreach_set('value',values)
    # Preserve the existing action curves. Grip 5 and 6 extend the range
    # for the tighter, celebratory fist without changing ball-contact poses.
    obj.shape_key_add(name='Basis')
    hand_articulation.update_keys(obj,ids,rest)
    for step in range(1,5):
        key=obj.data.shape_keys.key_blocks['Grip %d'%step]
        key_shape(key,[max(0,1-abs(f['curl']*4-step)) for f in source['frames']])


def aim(obj,loc,target):
    obj.location=loc
    obj.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()


def studio(scene):
    coll=bpy.data.collections.new('摄影棚 • Cameras and lights')
    scene.collection.children.link(coll)
    scene.world=bpy.data.worlds.new('Arena sky')
    scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes['Background']
    bg.inputs['Color'].default_value=(.29,.39,.61,1)
    bg.inputs['Strength'].default_value=.32
    def softbox(name,location,energy,size,tint):
        light=bpy.data.lights.new(name,'AREA')
        light.shape='DISK'
        light.energy=energy
        light.size=size
        light.color=tint
        obj=link(coll,name,light)
        aim(obj,location,(0,0,1.33))
        obj.hide_set(True)
    softbox('Key',(-2.4,-3.5,4.5),470,3.1,(1,.89,.785))
    softbox('Fill',(2.65,-2.65,2.5),220,2.8,(.83,.9,1))
    softbox('Edge',(0,1.15,3.8),365,2.4,(.55,.78,1))
    # A seamless curved cyclorama with a subtle cool gradient from the lights.
    edge=[(-10,0),(.95,0)]+[(.95+1.4*sin(k*.05),1.4*(1-cos(k*.05))) for k in range(1,32)]+[(2.35,9)]
    mesh=bpy.data.meshes.new('Cyclorama')
    mesh.from_pydata([(x,y,z) for y,z in edge for x in (-10,10)],[],
                     [(j,j+1,j+3,j+2) for j in range(0,2*len(edge)-2,2)])
    for p in mesh.polygons:p.use_smooth=True
    mesh.materials.append(mkm('Deep court',.4,.18,ink=(.018,.055,.122)))
    link(coll,'背景板',mesh)
    def camera(name,width,level,height):
        obj=link(coll,name,bpy.data.cameras.new(name))
        obj.data.type='ORTHO'
        obj.data.ortho_scale=width
        aim(obj,(0,-6,height),(0,0,level))
        return obj
    camera('Portrait',4.23,1.416,1.73)
    scene.camera=camera('Action',5.94,1.47,1.86)


def assemble(people):
    scene=bpy.context.scene
    scene.render.fps=30
    scene.frame_start=1
    scene.frame_end=133
    scene.render.engine='CYCLES'
    scene.cycles.samples=24
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.render.resolution_x=1920
    scene.render.resolution_y=1080
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    for j,i in enumerate((0,3,2,1)):
        coll,parts=people[i]
        src=json.loads(gzip.decompress((RIG/('athlete-%d.json.gz'%i)).read_bytes()))
        frames=src['frames']
        assert len(frames)==scene.frame_end
        rest=[matrix(m) for m in frames[0]['m']]
        rig=make_rig(coll,'农林 %02d • Rig'%src['number'],rest,frames,src['moves'])
        body(coll,rig,src,rest)
        attach_heads(coll,rig,parts,rest,frames)
        # The widest simultaneous extension of two adjacent players spans
        # 1.044 m. Leave clearance even during the second, diving sequence.
        rig.location.x=(j-1.5)*1.09
        rig.scale.x=src['width']
        rig['moves']=' / '.join(src['moves'])
    for t,label in ((1,'准备'),(28,'垫球 / 扣球 / 拦网 / 二传'),(68,'第二组'),(94,'发球 / 轻吊 / 鱼跃 / 垫球')):
        scene.timeline_markers.new(label,frame=t)
    from attack_actions import build as build_attacks
    build_attacks()
    studio(scene)
    bpy.ops.object.select_all(action='DESELECT')
    scene.frame_set(1)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.region_3d.view_perspective='CAMERA'
            space.overlay.show_overlays=False
            space.shading.color_type='VERTEX'
            space.shading.type='MATERIAL'
            space.shading.use_scene_world=True
            space.shading.use_scene_lights=True
    scene.render.filepath='//renders/'
    detailed=len(people)>14
    dest=Path(os.getenv('STUDIO_DIR',str(PROJECT/'blender')))/('农林队典藏.blend' if detailed else '农林队.blend')
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)
