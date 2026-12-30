"""Build the 18-panel match ball. Blender -b -t 4 -P match_ball.py -- /path/to/godot
The .blend embeds its artwork. Godot only converts the final mesh and atlas,
using an isolated temporary project, without running the game or editor.
"""
from pathlib import Path
import bpy, math, numpy as np, struct, subprocess, sys, tempfile
from mathutils import Vector

HERE = Path(__file__).resolve().parent
OUT = HERE.parent/'godot'/'assets'/'match_ball'
OUT.mkdir(parents=True, exist_ok=True)
R = .105
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.name='巅峰 6V6 · 比赛用球'
scene.unit_settings.length_unit='MILLIMETERS'
scene.view_settings.view_transform='Standard'

# Design in millimetres. Each colourway has a separate cell in a 2x2 atlas.
W,H=384,1024
y,x=np.mgrid[:H,:W]
x=(x+.5)*50/W
y=(y+.5)*150/H
atlas=np.empty((H*2,W*2,4),np.uint8)
def paint(c,mask,hexcode):
    c[mask]=list(bytes.fromhex(hexcode))
for k in range(4):
    c=np.empty((H,W,3),np.uint8)
    c[:]=list(bytes.fromhex(['FFD329','1646CA','FAFCFF','1646CA'][k]))
    sweep=(x-.00152*(y-31)**2)
    if k==0:
        paint(c,sweep<5,'FFB014')
        paint(c,(sweep>6)&(sweep<6.8),'FFE785')
    elif k==2:
        paint(c,sweep<3,'D6E8FF')
        paint(c,(sweep>4)&(sweep<4.6),'3188E7')
        # Offset mountain ridges, underline and speed marks on the white grain.
        a,b=y-75,25-x
        a=a-.22*b
        paint(c,(b<11-1.1*abs(a-2))&(b>4-1.1*abs(a-2))&(b>-5),'0D2966')
        paint(c,(b<6-abs(a+8))&(b>0-abs(a+8))&(a<-5)&(b>-5),'1766E0')
        paint(c,(b<-6.5)&(b>-9)&(a>-18)&(a<8),'F7AD00')
        for i in range(3):
            paint(c,(a>9+3*i)&(a<11+3*i)&(b<-6.5)&(b>-9),'1344B1')
    else:
        paint(c,sweep<7,'10297B')
        paint(c,(sweep>7)&(sweep<8.25),'56DDF9')
        paint(c,(sweep>9.4)&(sweep<10),'70A4FF')
        paint(c,50-x<.00099*(y-16)**2,'1A61E2')
        if k==3:
            d=np.hypot(x-25,y-75)
            paint(c,d<4.4,'E3EBFF')
            paint(c,d<3.85,'0F1629')
            paint(c,d<3.18,'383B43')
            paint(c,d<1.05,'070C1A')
    edge=np.minimum.reduce([x,50-x,y,150-y])
    shade=.49+.51*np.clip(edge/.54,0,1)
    cell=atlas[(k//2)*H:(k//2+1)*H,(k%2)*W:(k%2+1)*W]
    cell[:,:,:3]=np.rint(c*shade[:,:,None])
    cell[:,:,3]=255
im=bpy.data.images.new('Peak · Match leather',width=2*W,height=2*H,alpha=False)
im.pixels.foreach_set((atlas.astype(np.float32)/255.).ravel())
im.pack()
mat=bpy.data.materials.new('PU · 细纹合成皮革')
mat.use_nodes=True
nodes=mat.node_tree.nodes
links=mat.node_tree.links
bs=nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value=.49
image=nodes.new('ShaderNodeTexImage')
image.image=im
image.location=(-440,300)
links.new(image.outputs['Color'],bs.inputs['Base Color'])
tex=nodes.new('ShaderNodeTexCoord')
tex.location=(-960,-100)
noise=nodes.new('ShaderNodeTexVoronoi')
noise.location=(-720,-100)
noise.inputs['Scale'].default_value=760
noise.inputs['Randomness'].default_value=.35
links.new(tex.outputs['Object'],noise.inputs['Vector'])
bump=nodes.new('ShaderNodeBump')
bump.location=(-400,-60)
bump.inputs['Strength'].default_value=.34
bump.inputs['Distance'].default_value=.00013
links.new(noise.outputs['Distance'],bump.inputs['Height'])
links.new(bump.outputs['Normal'],bs.inputs['Normal'])

# Rolled bevels at all four edges. Bias the sampling around the 1.4 mm lip.
def sample(n,mm):
    e=[0,.34/mm,.8/mm,1.45/mm]
    return e[:-1]+list(np.linspace(e[-1],1-e[-1],n+1))+[1-i for i in reversed(e[:-1])]
axes=[Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1))]
def point(side,strip,u,v):
    sign=1 if side<3 else -1
    x=(strip+u)*2/3-1
    y=v*2-1
    bow=(1-x*x)*(1-y*y)
    du=math.tan((x+.285*bow)*math.pi/4)
    dv=math.tan((y+.14*x*bow)*math.pi/4)
    return (axes[side%3]*sign+axes[(side+1)%3]*du*sign+axes[(side+2)%3]*dv).normalized()
def depth(u,v,k):
    edge=min(u*50,(1-u)*50,v*150,(1-v)*150)
    bevel=.76*max(0.,1-edge/1.45)**2
    if k==3:
        d=math.hypot(u*50-25,v*150-75)
        bevel+=.39*max(0.,1-d/4)**2+.23*math.exp(-((d-3.7)/.42)**2)
    return bevel*.001
def position(u,v):
    return point(side,strip,u,v)*(R-depth(u,v,k))
def normal(u,v):
    du=position(u+.00015,v)-position(u-.00015,v)
    dv=position(u,v+.00005)-position(u,v-.00005)
    return du.cross(dv).normalized()
vertices=[]
indices=[]
for panel in range(18):
    side,strip=divmod(panel,3)
    k=strip if side%2==0 or side==3 else (strip+1)%3
    if panel==1:k=3
    us,vs=sample(10,50),sample(30,150)
    if k==3:
        for vals,mm in ((us,50),(vs,150)):
            vals[:]=sorted([i for i in vals if abs(i-.5)*mm>5.2]+[.5+s/mm for s in np.linspace(-5,5,21)])
    vs3,ns,uvs,quads=[],[],[],[]
    base=len(vertices)
    for j,v in enumerate(vs):
        for i,u in enumerate(us):
            p=position(u,v)
            n=normal(u,v)
            assert abs(p.length-R)<.00081 and p.dot(n)>.025
            vs3.append(p)
            ns.append(n)
            uvs.append(((u+k%2)/2,(v+k//2)/2))
            vertices.append((p.x,p.z,-p.y,n.x,n.z,-n.y,u,v,k,panel))
            if i and j:
                d=j*len(us)+i
                a=d-len(us)-1
                quads.append((a,a+1,d,d-1))
    mesh=bpy.data.meshes.new('Panel %02d'%(panel+1))
    mesh.from_pydata(vs3,[],quads)
    mesh.update()
    assert not mesh.validate()
    uv=mesh.uv_layers.new(name='Leather')
    for loop in mesh.loops:uv.data[loop.index].uv=uvs[loop.vertex_index]
    for poly in mesh.polygons:poly.use_smooth=True
    mesh.normals_split_custom_set_from_vertices(ns)
    mesh.materials.append(mat)
    obj=bpy.data.objects.new('%02d · '%(panel+1)+['琥珀','钴蓝','雪峰','气阀'][k],mesh)
    scene.collection.objects.link(obj)
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        assert tri.normal.dot(mesh.vertices[tri.vertices[0]].co)>.01
        indices.extend(base+t for t in reversed(tri.vertices))
bpy.ops.mesh.primitive_uv_sphere_add(segments=64,ring_count=32,radius=R-.0012)
lining=bpy.context.object
lining.name='内胆'
rubber=bpy.data.materials.new('深蓝橡胶')
rubber.diffuse_color=(.01,.018,.045,1)
lining.data.materials.append(rubber)
for a in bpy.context.screen.areas:
    if a.type=='VIEW_3D':
        a.spaces.active.region_3d.view_distance=.48
        a.spaces.active.shading.color_type='TEXTURE'
        a.spaces.active.overlay.show_overlays=False
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'比赛球.blend'),compress=True)
print('Ball mesh:',len(vertices),'vertices,',len(indices)//3,'triangles')

CONVERT = """
extends SceneTree
func _initialize() -> void:
    var dst := OS.get_cmdline_user_args()[0]
    var f := FileAccess.open("res://ball.bin", FileAccess.READ)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count := f.get_32()
    var size := f.get_32()
    for i in count:
        var p := Vector3(f.get_float(), f.get_float(), f.get_float())
        st.set_normal(Vector3(f.get_float(), f.get_float(), f.get_float()))
        st.set_uv(Vector2(f.get_float(), f.get_float()))
        st.set_uv2(Vector2(f.get_float(), f.get_float()))
        st.add_vertex(p)
    for i in size:
        st.add_index(f.get_32())
    st.generate_tangents()
    var mesh := st.commit()
    var img := Image.create_from_data(f.get_32(),f.get_32(),false,Image.FORMAT_RGBA8,f.get_buffer(f.get_length()-f.get_position()))
    img.generate_mipmaps()
    var tex := ImageTexture.create_from_image(img)
    if ResourceSaver.save(mesh,dst+"/panels.res",ResourceSaver.FLAG_COMPRESS) != OK or ResourceSaver.save(tex,dst+"/leather.res",ResourceSaver.FLAG_COMPRESS) != OK:
        quit(1)
        return
    var check := ResourceLoader.load(dst+"/panels.res") as ArrayMesh
    var paint := ResourceLoader.load(dst+"/leather.res") as Texture2D
    if not check or not paint or check.surface_get_array_len(0)!=count or check.surface_get_array_index_len(0)!=size or paint.get_width()!=img.get_width():
        quit(1)
        return
    print("Verified ",check.get_aabb()," ; ",paint.get_size())
    quit()
"""
if '--' in sys.argv:
    godot=Path(sys.argv[sys.argv.index('--')+1]).resolve()
    scratch=HERE.parents[1]/'tmp'/'ball29'
    scratch.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as tmp:
        work=Path(tmp)
        (work/'project.godot').write_text('config_version=5\n')
        (work/'convert.gd').write_text(CONVERT,encoding='utf-8')
        with (work/'ball.bin').open('wb') as f:
            f.write(struct.pack('<II',len(vertices),len(indices)))
            f.write(np.array(vertices,dtype='<f4').tobytes())
            f.write(np.array(indices,dtype='<u4').tobytes())
            f.write(struct.pack('<II',2*W,2*H))
            f.write(atlas.tobytes())
        subprocess.run([str(godot),'--headless','--path',tmp,'--script','convert.gd','--',OUT.as_posix()],check=True,timeout=30)
