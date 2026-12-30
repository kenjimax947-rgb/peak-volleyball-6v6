"""Register the four original diffuse references to the neutral facial cage.
Use a thin plate spline in neutral coordinates before subdivision and rigging.
The sclera, cornea, lashes, mouth cavity and moving lids remain geometry.
"""
import bpy
import numpy as np
from mesh_tools import smooth, bell, attr, PROJECT

# Center line, eye level, interocular half-distance, nose width, alar base,
# lip half-width, oral fissure and chin. Coordinates in 1254px atlas space.
SCANS = [(327,195,102,61,352,76,425,559), (948,191,97,59,349,70,424,568),
         (324,820,102,64,971,77,1051,1186),(949,822,100,62,982,76,1060,1194)]
MAP = [3,2,1,0,1,3,2,1,0,3,0,2,1,0,3,2,0,1,2,3,1,0,2,1,3,0]

def thin_plate(p,src,dst):
    def radial(a):
        d=((a[:,None,:]-src[None,:,:])**2).sum(axis=2)
        return d*np.log(d+1.e-12)
    def affine(a):return np.c_[a,np.ones(len(a))]
    basis=affine(src)
    mat=np.block([[radial(src)+np.eye(len(src))*2.e-5,basis],[basis.T,np.zeros((3,3))]])
    coeff=np.linalg.solve(mat,np.vstack([dst,np.zeros((3,2))]))
    return np.c_[radial(p),affine(p)] @ coeff

def register(idx,raw):
    tile=MAP[idx]
    cx,eye,w,nw,base,mw,mouth,chin=SCANS[tile]
    flip=-1 if idx>=4 and idx%3!=0 else 1
    anchors=[]
    def mark(x,z,dx,y):
        anchors.append((x,z,cx+dx*flip,y))
    mark(0,375,0,eye-169)
    mark(0,331,0,eye-50)
    mark(0,308,0,eye)
    mark(0,274,2,base-43)
    mark(0,258,2,base)
    mark(0,239,1,mouth-27)
    mark(0,229.5,1,mouth)
    mark(0,219,0,mouth+32)
    mark(0,177,0,chin-7)
    for s in [-1,1]:
        mark(70*s,366,s*179,eye-151)
        mark(15*s,324,s*42,eye-37)
        mark(38*s,327,s*113,eye-55-(idx%3)*2)
        mark(63*s,326,s*184,eye-52)
        # Map just beyond the photographed lashes, never project a second iris.
        mark(20*s,306,s*(w-51),eye+14)
        mark(35*s,315,s*w,eye-21)
        mark(35*s,302.5,s*w,eye+19)
        mark(52*s,309,s*(w+53),eye)
        mark(69*s,300,s*185,eye+27)
        mark(10*s,264,s*nw*.54,base-14)
        mark(20*s,264,s*nw,base-9)
        mark(57*s,268,s*155,base-13)
        mark(29*s,229,s*mw,mouth+4)
        mark(56*s,230,s*149,mouth)
        mark(36*s,197,s*96,chin-49)
    a=np.array(anchors,dtype=float)
    uv=thin_plate(np.array(raw)[:,[0,2]]/100,a[:,:2]/100,a[:,2:])
    lo=np.array([tile%2,tile//2])*627
    uv=np.clip(uv,lo+6,lo+621)/1254
    weights=[]
    for x,y,z in raw:
        ax=abs(x)
        front=smooth(-58,-109,y)*smooth(87,61,ax)
        forehead=smooth(381,357,z)
        jaw=smooth(177,199,z)
        eyelid=bell(ax-35,15)*bell(z-308,5.4)
        inner=smooth(137,147,-y) if abs(z-229)<8 and ax<26 else 1.
        weights.append(front*forehead*jaw*(1-.88*eyelid)*(.44+.56*inner))
    return uv,weights

def bind(obj,idx,raw,skin):
    m=obj.data
    uv,weights=register(idx,raw)
    extra=len(m.vertices)-len(raw)
    uv=np.vstack((uv,np.zeros((extra,2))))
    weights.extend([0.]*extra)
    attr(m,'DiffuseU','FLOAT',uv[:,0].tolist())
    attr(m,'DiffuseV','FLOAT',uv[:,1].tolist())
    attr(m,'Coverage','FLOAT',weights)
    tex=m.uv_layers.new(name='Complexion')
    for loop in m.loops:
        u,v=uv[loop.vertex_index]
        tex.data[loop.index].uv=(u,1.-v)
    material=m.materials[0].copy()
    m.materials[0]=material
    material.name='Portrait • %02d'%idx
    tree=material.node_tree
    paint=next(n for n in tree.nodes if n.type=='VERTEX_COLOR')
    paint.location=(-810,320)
    image=tree.nodes.new('ShaderNodeTexImage')
    image.location=(-890,-15)
    image.image=bpy.data.images.load(str(PROJECT/'godot/assets/complexion.png'),check_existing=True)
    if not image.image.packed_file:image.image.pack()
    mask=tree.nodes.new('ShaderNodeAttribute')
    mask.attribute_name='Coverage'
    mask.location=(-820,550)
    mix=tree.nodes.new('ShaderNodeMixRGB')
    mix.location=(-340,260)
    tone=tree.nodes.new('ShaderNodeMixRGB')
    tone.blend_type='MULTIPLY'
    tone.location=(-550,30)
    tone.inputs[0].default_value=1
    rgb=[(skin>>s)&255 for s in [16,8,0]]
    tone.inputs[2].default_value=(*[(x/y)**1.6 for x,y in zip(rgb,[213,155,123])],1.)
    link=tree.links.new
    link(image.outputs['Color'],tone.inputs[1])
    link(mask.outputs['Fac'],mix.inputs[0])
    link(paint.outputs['Color'],mix.inputs[1])
    link(tone.outputs[0],mix.inputs[2])
    bs=tree.nodes['Principled BSDF']
    link(mix.outputs[0],bs.inputs['Base Color'])
    bump=tree.nodes.new('ShaderNodeBump')
    bump.location=(-280,-75)
    bump.inputs['Distance'].default_value=.00028
    bump.inputs['Strength'].default_value=.27
    link(mix.outputs[0],bump.inputs['Height'])
    link(bump.outputs[0],bs.inputs['Normal'])
