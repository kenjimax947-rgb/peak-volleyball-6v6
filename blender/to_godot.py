"""Export meshes and relative joint animation from the editable Blender file.
Run Blender in background on 农林队典藏.blend with this file. Metres, Y up, -Z
forward. No browser, network or JavaScript is required to rebuild the game.
"""
from pathlib import Path
import sys, gzip, json, struct
import bpy, numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0,str(Path(__file__).resolve().parent))
from mesh_tools import PROJECT, RIG, HAIR, FACE, LASH, IRIS, SPARK, WHITE
from studio import BONES, matrix, C
from attack_actions import START, SAMPLES, IMPACT, jump_height
from jerseys import make_shirts

ROOT=PROJECT/'godot'/'assets'
ROOT.mkdir(parents=True,exist_ok=True)
actors=[json.loads(gzip.decompress((RIG/('athlete-%d.json.gz'%i)).read_bytes())) for i in range(4)]
palette=json.loads((RIG/'palette.json').read_text())
numbers=[7,12,3,9,11,5,2,10,6,13,8,4,18,15]
builds=[0,1,2,3,0,3,3,0,3,0,3,0,3,0]
if any(o.get('player_id')==25 for o in bpy.context.scene.objects):
    builds.extend([3,3,0,1,0,2,0,0,3,0,3,3])
    for i in range(14,26):
        face=next(o for o in bpy.context.scene.objects if o.get('player_id')==i and o.get('region')==FACE)
        palette.append(face['skin_srgb'])
def bytes32(t):return struct.pack('<I',int(t))

def parts(i):
    return sorted((o for o in bpy.context.scene.objects if o.type=='MESH' and o.get('player_id')==i),
                  key=lambda o:o['region'])

def swatch(color):return np.array([(color>>s)&255 for s in (16,8,0)])/255
def recolor(c,i,b,cloth):
    r,g,blue=c
    if i==b:return c
    if cloth in (3,4,5):
        # Indigo and ice accents map to scarlet and amber on the away kit.
        if 6<=i<12 or i==13 or i>=20:
            if blue>.55 and blue>r*1.55:
                return [blue*.97,g*.71+.03,.13+.22*r]
        return c
    if r>.41 and r>blue*1.28 and g>.26 and g>blue*.92:
        return list(np.clip(np.array(c)*swatch(palette[i])/swatch(palette[b]),0,1))
    if cloth==2 and i in (12,13):return [.93,.965,.994] if i==12 else [.16,.14,.225]
    if (6<=i<12 or i==13 or i>=20) and blue>r*1.21 and blue>g*1.08:
        return [blue*.94, min(.98,g*.69+.02),r*.57+blue*.29]
    return c

# Bake the actual editable hand keys, including normals. Use one row pair
# per key and a single texture shared by all bodies and player numbers.
hand_tables={}

def export_hands(mesh, bones, inv, body, channel):
    keys=mesh.shape_keys.key_blocks if mesh.shape_keys else None
    if not keys or not keys.get('Grip 6'):return
    group=np.asarray(bones)
    indices=np.r_[np.flatnonzero(group==5),np.flatnonzero(group==8)]
    count=len(indices)
    assert 0<count<=2048  # EXACT half-precision integer indices.
    channel[indices,3]=np.arange(count)+1
    if body in hand_tables:return
    table=np.zeros((14,count,4),dtype='<f2')
    def pose_data(key):
        co=np.empty(len(mesh.vertices)*3,dtype='f')
        key.data.foreach_get("co",co)
        normals=np.asarray(key.normals_vertex_get(),dtype='f').reshape((-1,3))
        return co.reshape((-1,3))[indices],normals[indices]
    xyz,normal=pose_data(keys[0])
    for step in range(1,7):
        v,n=pose_data(keys["Grip %d"%step])
        for k in (5,8):
            hand=group[indices]==k
            local=np.asarray(inv[k].to_3x3()).T
            table[step*2,hand,:3]=(v[hand]-xyz[hand])@local
            table[step*2+1,hand,:3]=(n[hand]-normal[hand])@local
    assert np.isfinite(table).all()
    hand_tables[body]=table

def write_hands():
    if not hand_tables:return
    tables=np.concatenate([hand_tables[i] for i in range(len(hand_tables))])
    with (ROOT/'grip.vbr').open('wb') as f:
        f.write(b'HND1'+bytes32(tables.shape[1])+bytes32(tables.shape[0])+bytes32(len(builds)))
        f.write(bytes(14*i for i in builds))
        f.write(tables.tobytes())
    print('Hand shapes',tables.shape)

def actor(i):
    positions=[];normals=[];colors=[];uv=[];props=[];indices=[]
    b=builds[i]; source=actors[b];g=source['geo']
    obj=bpy.data.objects['农林 %02d • 运动装备'%source['number']]
    mesh=obj.data
    if mesh.attributes.get('Part'):
        attr=lambda key:[p.value for p in mesh.attributes[key].data]
        g={'bones':attr('Part'),'tex':attr('Surface'),'seams':[],
           'uv':[q for uv_pair in zip(attr('PrintU'),attr('PrintV')) for q in uv_pair]}
    rests=[matrix(m) for m in source['frames'][0]['m']]
    inv=[m.inverted() for m in rests]
    # Convert every body vertex to the same rest space. This lets the
    # shoulders and elbows retain Blender's blended vertex-group weights.
    # The head parts already live at the head joint's origin.
    bind=[m @ C if j!=2 else Matrix.Identity(4) for j,m in enumerate(inv)]
    groups={a.index:BONES.index(a.name) for a in obj.vertex_groups if a.name in BONES}
    blends=[]
    col=mesh.color_attributes['Paint'].data
    mesh.calc_loop_triangles()
    smooth=[p.normal.copy() for p in mesh.vertices]
    if mesh.has_custom_normals:
        summed=[Vector((0.,0.,0.)) for _ in smooth]
        for loop in mesh.loops:
            summed[loop.vertex_index]+=mesh.corner_normals[loop.index].vector
        for j,n in enumerate(summed):
            if n.length_squared>1e-8:smooth[j]=n.normalized()
    for j,p in enumerate(mesh.vertices):
        k=g['bones'][j]
        positions.append(tuple(C @ p.co))
        normals.append(tuple(C.to_3x3() @ smooth[j]))
        joints=[(a.weight,groups[a.group]) for a in p.groups if a.group in groups and a.weight>1.e-6]
        joints=sorted(joints,reverse=True)[:4] or [(1.,k)]
        assert all(idx!=2 for _,idx in joints)
        blends.append(joints)
        colors.append([*recolor(list(col[j].color_srgb[:3]),i,b,g['tex'][j]),1])
        if k in (5,8):
            local=inv[k] @ p.co
            uv.append([local.x,local.y])
        else:
            uv.append([g['uv'][2*j],1-g['uv'][2*j+1]])
        # The spare channel carries lateral finger spread for the live grip.
        props.append((local.z if k in (5,8) else g['tex'][j],k))
    for a,bb in zip(g['seams'][::2],g['seams'][1::2]):
        normals[a]=normals[bb]=tuple((Vector(normals[a])+Vector(normals[bb])).normalized())
    for tri in mesh.loop_triangles:indices.extend(reversed(tri.vertices[:]))
    head=parts(i)
    # Keep the editable iris meshes in Blender. Godot draws the iris on
    # the curved eye so its edge cannot clip the white as the player turns.
    live_eye=any(ob['region']==WHITE and ob.get('metric_eyes') for ob in head)
    face_data=None
    for part in head:
        if live_eye and part['region'] in (IRIS,SPARK):continue
        m=part.data
        start=len(positions)
        c=m.color_attributes['Paint'].data
        u=m.attributes['ParamU'].data
        v=m.attributes['ParamV'].data
        mat=C @ part.matrix_basis
        normal=mat.to_3x3().inverted().transposed()
        region=part['region']
        jaw=m.attributes.get('Jaw') if region==FACE else None
        if region==FACE and m.attributes.get('DiffuseU'):
            face_start=start
            face_data=np.ones((len(m.vertices),4),dtype='<f2')
            for slot,attr in enumerate(('DiffuseU','DiffuseV','Coverage')):
                face_data[:,slot]=[a.value for a in m.attributes[attr].data]
            assert np.isfinite(face_data).all() and (face_data[:,2]>.7).sum()>500
        for j,p in enumerate(m.vertices):
            positions.append(tuple(mat @ p.co))
            normals.append(tuple((normal @ p.normal).normalized()))
            # Alpha is opaque in the spatial shader; use its spare byte for
            # the jaw weight. Older rigs with no Jaw attribute stay at rest.
            colors.append([*c[j].color_srgb[:3],1.-jaw.data[j].value if jaw else 1.])
            uv.append((u[j].value,v[j].value))
            props.append((-10 if region==WHITE and live_eye else -region,2))
        m.calc_loop_triangles()
        for tri in m.loop_triangles:indices.extend(start+k for k in reversed(tri.vertices[:]))
    # Clockwise indexed triangles. A single draw includes the whole kit,
    # face, eyes, limbs and the highlighted jersey number.
    n=len(positions)
    assert len(indices)%3==0 and max(indices)<n
    bones=np.zeros((n,4),dtype='<i4')
    bones[:,0]=np.array(props)[:,1]
    weight=np.zeros((n,4),dtype='<f4')
    weight[:,0]=1
    for row,entries in enumerate(blends):
        norm=sum(v for v,_ in entries)
        for slot,(value,idx) in enumerate(entries):
            bones[row,slot]=idx
            weight[row,slot]=value/norm
    assert np.allclose(weight.sum(axis=1),1) and np.isfinite(normals).all()
    with (ROOT/('player%02d.vbr'%i)).open('wb') as f:
        f.write((b'VBR6' if face_data is not None else b'VBR5')+bytes32(n)+bytes32(len(indices)))
        f.write(np.array([m[row][col] for m in bind for col in range(4) for row in range(3)],dtype='<f4').tobytes())
        for a in (positions,normals,colors,uv,props):f.write(np.array(a,dtype='<f4').tobytes())
        f.write(bones.tobytes()+weight.tobytes()+np.array(indices,dtype='<i4').tobytes())
        if face_data is not None:
            # RGBA16F custom channel. UV0 still carries the animated eyelids.
            channel=np.zeros((n,4),dtype='<f2')
            # Rest coordinates for fine skin grain fixed to the moving limbs.
            channel[:len(blends),:3]=np.asarray(positions[:len(blends)])
            channel[face_start:face_start+len(face_data)]=face_data
            export_hands(mesh,g['bones'],inv,b,channel)
            f.write(channel.tobytes())
    print('Player',i,n,'verts',len(indices)//3,'triangles',int((weight[:,1]>0).sum()),'blends')

def animation():
    # Preserve the poses of the animated .blend, including subsequent edits.
    scene=bpy.context.scene
    previous=scene.frame_current
    takes={}
    rigs=[]
    for i,source in enumerate(actors):
        rig=bpy.data.objects['农林 %02d • Rig'%source['number']]
        rest=[matrix(m) for m in source['frames'][0]['m']]
        offset=[rig.data.bones[k].matrix_local.inverted()@r for k,r in zip(BONES,rest)]
        rigs.append((rig,offset))
    actions=rigs[3][0].get('attack_takes','').split(',') if 'attack_takes' in rigs[3][0] else []
    for f in range(max(133,START-1+SAMPLES*len(actions))):
        scene.frame_set(f+1)
        bpy.context.view_layer.update()
        for i,(rig,offset) in enumerate(rigs):
            if not f and i!=0: continue
            if f>=133 and i!=3:continue
            attack=i==3 and actions
            if attack:
                cycle,tick=divmod(f+1-START,SAMPLES)
                take=actions[cycle]
            else:
                take=actors[i]['moves'][int(f>66)] if f else 'rest'
            if i==1 and take=='dig':continue
            tr=[C @ rig.pose.bones[k].matrix @ off for k,off in zip(BONES,offset)]
            t=((f-1)%66+1-27)/30
            # A physics CharacterBody supplies the vertical flight. Strip the
            # baked translation so different jump speeds never cause double lift.
            if attack:
                for m in tr:m.translation.y-=jump_height(tick-IMPACT)
            elif take in ('block','serve','spike','tip'):
                lift=max(0,tr[0].translation.y-.932) if -.307<t<.343 else 0
                for m in tr:m.translation.y-=lift
            vals=[round(m[j][k],7) for m in tr for k in range(4) for j in range(3)]
            if attack:
                keys=bpy.data.objects['农林 09 • 运动装备'].data.shape_keys.key_blocks
                vals.append(sum(keys['Grip %d'%n].value*n*.25 for n in range(1,5)))
            else:
                vals.append(actors[i]['frames'][f]['curl'])
            takes.setdefault(take,[]).append(vals)
    scene.frame_set(previous)
    with (ROOT/'motion.vbr').open('wb') as file:
        file.write(b'VBM4'+bytes32(len(takes)))
        for name,arr in takes.items():
            file.write(name.encode().ljust(8,b' ')+bytes32(len(arr)))
            file.write(np.array(arr,dtype='<f4').tobytes())
    print('Motion',[(k,len(v)) for k,v in takes.items()])

if '--motion-only' not in sys.argv:
    if '--legacy' not in sys.argv and (len(builds)!=26 or not all(
            any(p['region']==FACE and p.data.attributes.get('DiffuseU') for p in parts(i))
            for i in range(26))):
        raise RuntimeError('Open 农林队典藏.blend to export VBR6. Use --legacy only for the old VBR5 projects.')
    for i in range(len(builds)):actor(i)
    write_hands()
    if '--models-only' not in sys.argv:make_shirts(ROOT,numbers)
if '--models-only' not in sys.argv:animation()
