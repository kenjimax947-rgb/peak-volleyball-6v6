"""Small modelling tools shared by the head, hair and kit builders.
Coordinates are millimetres while sculpting, Blender axes (+Z up, -Y front).
Colour swatches and interpolated values in this module are display RGB, 0..255.
"""
import bpy
from mathutils import Vector
from math import sin, cos, pi, exp
from pathlib import Path

PROJECT=Path(__file__).resolve().parent.parent
TOOLS=PROJECT.parent/'.volley-tools'
RIG=PROJECT/'blender'/'rig'
ASSETS=PROJECT/'assets'
FACE, HAIR, IRIS, RIM, LASH, WHITE, SPARK, LIPS, CAP = range(1,10)
NAMES=['','Skin','Locks','Iris','Frames','Brows','Sclera','Glints','Mouth','Scalp']

def rgb(col):
    if isinstance(col,int): return Vector(((col>>16)&255,(col>>8)&255,col&255))
    return Vector(col)
def clamp(x,lo=0,hi=1):
    return max(lo,min(hi,x))
def mix(a,b,t): return a+(b-a)*t
def smooth(a,b,t):
    t=clamp((t-a)/(b-a))
    return t*t*(3-2*t)
def bell(v,k): return exp(-(v/k)**2)
def color(a,b,t): return rgb(a).lerp(rgb(b),clamp(t))
def vector(v): return Vector(v)
def bez(a,b,c,d,t):
    u=1-t
    return (a*u**3+b*(3*t*u*u)+c*(3*t*t*u)+d*t**3)
def select(o):
    for old in bpy.context.selected_objects:
        old.select_set(False)
    bpy.context.view_layer.objects.active=o
    o.select_set(True)

def mkm(name,roughness=.5,specular=.27,skin=False,glow=0,ink=None):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    tree=mat.node_tree
    bs=tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=roughness
    bs.inputs['Specular IOR Level'].default_value=specular
    if skin:
        bs.inputs['Subsurface Weight'].default_value=.055
        bs.inputs['Subsurface Scale'].default_value=.004
    if ink is None:
        col=tree.nodes.new('ShaderNodeVertexColor')
        col.layer_name='Paint'
        col.location=(-440,295)
        tree.links.new(col.outputs['Color'],bs.inputs['Base Color'])
        if glow:
            tree.links.new(col.outputs['Color'],bs.inputs['Emission Color'])
            bs.inputs['Emission Strength'].default_value=glow
    else:
        bs.inputs['Base Color'].default_value=(*ink,1)
        mat.diffuse_color=(*ink,1)
    return mat

def surface(kind):
    name='ZAFU / '+NAMES[kind]
    if name in bpy.data.materials: return bpy.data.materials[name]
    rough=[0,.53,.52,.26,.27,.7,.33,.25,.5,.60][kind]
    spec=[0,.24,.18,.34,.38,.1,.22,.05,.2,.14][kind]
    mat=mkm(name,rough,spec,kind==FACE,1.3 if kind==SPARK else 0)
    if kind==HAIR:
        tree=mat.node_tree
        bs=tree.nodes['Principled BSDF']
        wave=tree.nodes.new('ShaderNodeTexWave')
        wave.inputs['Scale'].default_value=3.8
        wave.inputs['Distortion'].default_value=.85
        wave.inputs['Detail Scale'].default_value=1
        wave.location=(-780,-170)
        tex=tree.nodes.new('ShaderNodeTexCoord')
        tex.location=(-1000,-170)
        tree.links.new(tex.outputs['UV'],wave.inputs['Vector'])
        bump=tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.13
        bump.inputs['Distance'].default_value=.00019
        bump.location=(-420,-95)
        tree.links.new(wave.outputs['Fac'],bump.inputs['Height'])
        tree.links.new(bump.outputs['Normal'],bs.inputs['Normal'])
    return mat

def attr(mesh,name,kind,values):
    a=mesh.attributes.new(name,kind,'POINT')
    a.data.foreach_set('value',values)
    return a
def paint(mesh,colors):
    layer=mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='POINT')
    for a,c in zip(layer.data,colors):
        a.color_srgb=(*(clamp(k/255) for k in c),1)
    return layer

class Component:
    def __init__(self,kind):
        self.k=kind
        self.v=[];self.faces=[];self.c=[];self.uv=[]
    def point(self,p,col,u=0,v=0):
        self.v.append(Vector(p))
        self.c.append(rgb(col))
        self.uv.append((u,v))
        return len(self.v)-1
    def grid(self,n,m,sample,reverse=False,wrap=False):
        start=len(self.v)
        stride=n if wrap else n+1
        for j in range(m+1):
            for i in range(stride):
                self.point(*sample(i/n,j/m))
                if not j or (not i and not wrap): continue
                d=start+j*stride+i
                a=d-1 if i else d+stride-1
                q=(a-stride,d-stride,d,a)
                self.faces.append(q[::-1] if reverse else q)
    def tube(self,points,radius,col,sides=5,closed=False,initial=(0,-1,0)):
        points=[Vector(p) for p in points]
        old=Vector(initial);start=len(self.v)
        n=len(points)
        for j,p in enumerate(points):
            t=j/max(1,n-1)
            tangent=(points[(j+1)%n if closed else min(j+1,n-1)]-points[j-1 if j or closed else 0]).normalized()
            if abs(old.dot(tangent))>.991:
                old=tangent.orthogonal().normalized()
            side=(old-tangent*tangent.dot(old)).normalized()
            across=tangent.cross(side).normalized()
            old=side
            rad=radius(t) if callable(radius) else radius
            for i in range(sides):
                a=2*pi*i/sides
                c=col(t,a) if callable(col) else col
                self.point(p+rad*(cos(a)*side+sin(a)*across),c)
                if j or closed:
                    h=start+((j-1)%n)*sides
                    g=start+j*sides
                    l=(i+1)%sides
                    self.faces.append((h+i,h+l,g+l,g+i))
    def build(self,idx,coll):
        if not self.v:return None
        label='P%02d • %s'%(idx,NAMES[self.k])
        mesh=bpy.data.meshes.new(label)
        mesh.from_pydata([p*.001 for p in self.v],[],self.faces)
        mesh.update()
        for face in mesh.polygons: face.use_smooth=True
        paint(mesh,self.c)
        if self.k==HAIR:
            uv=mesh.uv_layers.new(name='Fibre')
            for loop in mesh.loops: uv.data[loop.index].uv=self.uv[loop.vertex_index]
        attr(mesh,'ParamU','FLOAT',[u for u,v in self.uv])
        attr(mesh,'ParamV','FLOAT',[v for u,v in self.uv])
        obj=bpy.data.objects.new(label,mesh)
        coll.objects.link(obj)
        obj['player_id']=idx
        obj['region']=self.k
        mesh.materials.append(surface(self.k))
        return obj
