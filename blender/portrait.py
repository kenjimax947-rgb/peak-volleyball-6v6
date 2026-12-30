"""Individual facial proportions, eyelids, corneas and prescription frames.
The neutral animation topology is from the CC0 Blender Studio head. All guides
are sculpt-space distances, independent of the photos and of screen pixels.
"""
import gzip, json
from math import sqrt, atan2
from mathutils.bvhtree import BVHTree
from mesh_tools import *

neutral, polygons=json.loads(gzip.decompress((Path(__file__).parent/'neutral-head.json.gz').read_bytes()))
# Breadth, lower-face length, mandible, bridge, brow, eyelid opening, canthus
# tilt, oral width, corner lift. The first portrait's face is an original.
profiles=[
    (.994, .969, -.026, 1.038, -1.34, 1.032, .76, 1.115, 3.78), # 7
    (1.026,.929, .022, .969, .94, 1.018, .13, 1.139, 4.94),    # 12
    (.983,1.002,-.029,1.047, .63, 1.049, .48, 1.103, 2.53),   # 3
    (1.017,.973, .020,1.083,-1.86, .985, 1.19,1.185, 2.29),   # 9
    (1.015,.996,-.016,1.02,-.86,.87,.8,1.07,1.8),
    (.992,1.037,.03,1.035,.9,.99,-.55,.976,.45),
    (1.027,.991,.055,.935,-1.4,.98,.86,1.16,-.48),
    (.966,1.009,-.004,1.045,1.18,1.025,-.77,1.028,1.4),
    (1.041,1.028,.038,.958,-1.4,.91,.44,1.21,-.46),
    (.99,.97,-.07,1.035,.86,.938,.15,1.009,1.1),
    (1.02,.949,.015,1.08,-.28,.94,.25,1.157,-.16),
    (.966,1.014,.042,.994,.13,.938,-.45,1.084,2.75),
    (1.016,.918,-.059,.98,1.2,1.09,.95,1.122,1.75),
    (.989,1.015,.013,1.05,.27,1.016,.007,1.092,.73),
    # Home bench, then away bench, in the same order as roster.gd.
    (.976,.956,-.046,.981,.63,1.02,.63,1.14,2.6),
    (1.03,1.02,.059,1.08,-1.8,.94,.06,1.05,.37),
    (.982,1.04,-.043,1.06,.41,.95,-.62,1.12,1.26),
    (1.02,.946,.018,.95,1.2,1.05,.72,1.08,2.55),
    (1.042,.993,.044,1.01,-1.4,.92,1.14,1.17,.58),
    (1.001,.97,-.026,1.031,.76,1.01,-.45,1.,2.4),
    (.964,.937,-.051,.97,1.1,1.07,.09,1.07,2.2),
    (1.003,1.003,.028,1.07,-1.08,.91,.42,1.16,.24),
    (1.035,1.048,.046,.962,-1.25,1.,-.47,1.14,1.22),
    (.973,.992,-.035,1.06,.92,1.06,.77,1.1,2.4),
    (1.044,.975,.065,1.08,-1.6,.89,1.06,1.19,-.31),
    (1.01,1.019,-.046,1.014,-.45,.952,.63,1.08,1.35),
]
def shape(i,X,Y,Z):
    # Bring the head pivot to the atlas joint and fit the neck socket.
    width,length,jaw,bridge,ridge,aperture,tilt,mouth,smile=profiles[i]
    a=abs(X); sign=-1 if X<0 else 1
    front=smooth(-42,-107,Y)
    eye=bell(a-35,22)*bell(Z-309,16)*front
    cheek=bell(a-47,29)*bell(Z-278,30)*front
    low=bell(Z-215,43)*smooth(20,-38,Y)
    lips=bell(a,29)*bell(Z-231,20)*front
    nose=bell(a,19)*bell(Z-274,20)*front
    brow=bell(a-32,34)*bell(Z-329,13)*front
    side=smooth(50,91,a)
    # More projection across the cheeks and orbital rim. Retain a real
    # profile, with the tip and lateral cartilages moving separately.
    x=X*.858*(1+(width-1)*(1-.88*side))
    x*=1+jaw*low+.021*cheek+(mouth-1)*lips
    # Keep the inner canthus fixed while widening the outer half of the orbit.
    x+=sign*((1.06+.094*(a-35))*eye-.87*nose)
    x+=.52*bell(Z-219,36)*front
    y=Y*.826+17.3
    y-=cheek*(2.52 if i<4 else 2.3)
    y-=(2.6 if i<4 else 1.3)*bell(a-54,19)*front*bell(Z-303,52)
    y+=nose*(3.6+(1-bridge)*48)+bell(a,14)*bell(Z-305,23)*front*(5.0 if i<4 else 2.4)
    y+=brow*(2.4+ridge*.54)
    y+=lips*(3.3 if i!=3 else 2.3)+bell(a,23)*bell(Z-193,16)*front*(.28 if i==3 else 1.23)
    y+=smooth(0,67,Y)*5.4
    z=41+.833*(Z-309)*(1+(length-1)*smooth(303,200,Z))
    z+=eye*((Z-308)*(aperture-1+(.0 if i<4 else .09))+tilt*(a-34)/12)
    z+=front*bell(Z-226,18)*(.78*smile*bell(a-25,16)+X*(.028 if i%2 else -.019))
    z+=front*bell(Z-250,54)*(1.22 if i in (1,3,12) else -.35)
    z+=.53*sign*brow
    # Compress the lip rolls around the resting seam. Bring the recessed
    # vermilion border forward so the lips meet without a black cavity.
    seam=Z-(229.5+.65*bell(a-9,6)-.7*smooth(12,25,a))
    seal=front*bell(a,25)*bell(seam,13)
    z-=seam*seal*(.157+.19*bell(seam,5))
    y-=seal*bell(seam,3)*smooth(-149,-144,Y)*2.55
    y-=front*bell(a,20)*bell(Z-211,10)*1.8
    # Round the chin, retain a shallow groove under the lower lip, and
    # distinguish the tip of the nose from the wings in profile.
    x*=1+.052*bell(Z-198,23)*front
    y-=front*(1.9*bell(a,11)*bell(Z-274,9)+1.28*bell(a,10)*bell(Z-294,20))
    y+=front*1.1*bell(a-12,5)*bell(Z-269,6)
    z-=front*1.8*bell(a-12,7)*bell(Z-264,9)
    # Sculpt individual contours beyond a simple uniform head scaling.
    if i==3:
        y-=2.1*bell(a,21)*bell(Z-194,13)*front
        x+=sign*(1.65*cheek-1.09*bell(Z-231,22)*bell(a-60,9))
        y-=1.45*bell(a-50,21)*bell(Z-304,21)*front
    elif i==1:
        x+=sign*1.84*bell(Z-255,30)*bell(a-65,24)
        y-=2.1*cheek
    elif i==2:
        z-=1.45*bell(Z-204,26)*front
        y+=1.35*bell(Z-255,34)*front
    # Support the lower lid with the cheek, carving the planes either side
    # of the bridge and under the cheekbone instead of a flat painted oval.
    y-=front*(1.45*bell(a-46,24)*bell(Z-287,17)+1.36*bell(a,9)*bell(Z-296,29))
    y+=front*(1.2*bell(a-57,23)*bell(Z-248,26)+1.3*bell(a-18,7)*bell(Z-277,14))
    x*=1.-(.043 if i!=1 else .025)*bell(Z-222,27)*smooth(12,43,a)*front
    z+=1.16*bell(a,16)*bell(Z-197,18)*front
    # A shallow philtrum, ridges either side and the central lower lip roll.
    y+=front*bell(Z-248,9)*(1.06*bell(a,3)-.67*bell(a-5,3.8))
    y-=front*.82*bell(Z-222,4)*bell(a,14)
    z+=front*bell(Z-230,8)*(.64*bell(a,10)-.57*bell(a-10,6))
    x*=1.+.097*front*bell(a,33)*bell(Z-230,12)
    # Soften the cheek silhouette and shape a firm, asymmetric jaw.
    x*=1.-(.049 if i!=1 else .033)*bell(a-69,26)*bell(Z-267,23)*front
    x*=1.+.057*bell(a-36,26)*bell(Z-205,17)*front
    y+=front*1.35*bell(a-36,17)*bell(Z-262,23)
    y-=front*1.68*bell(a-27,22)*bell(Z-325,10)
    y-=front*1.2*bell(a,13)*bell(Z-254,12)
    z-=front*1.38*bell(a,17)*bell(Z-265,11)
    z+=front*bell(a-13,13)*bell(Z-229,14)*1.22
    z+=front*1.46*bell(a,24)*bell(Z-185,16)
    # Define the jaw angle and shift the malar plane above the buccal hollow.
    # The same warp drives the eyelid and sclera to keep the orbit sealed.
    x*=1.+(.028+.51*jaw)*bell(Z-217,29)*smooth(38,65,a)
    x*=1.-.035*bell(Z-291,22)*smooth(39,64,a)*front
    y+=front*bell(Z-250,26)*bell(a-51,25)*(1.25+(i%5-2)*.38)
    y-=front*(1.4*bell(a-46,18)*bell(Z-291,13)+1.35*bell(a-33,21)*bell(Z-326,10))
    z-=eye*(Z-308)*(.104+.019*(i%4))
    z-=1.4*front*bell(Z-295,33)*bell(a-26,21)
    y-=front*bell(Z-270,21)*bell(a,10)*1.35
    x*=1.-.055*bell(Z-228,17)*front*bell(a-19,26)
    # Fit the supraorbital arch, lengthen the mid-face, then taper just
    # the lower jaw. The lid and the eyeball both use this deformation.
    z-=eye*((Z-308.6)*(.012 if i!=3 else .038)+.26)
    z-=front*(3.4 if i in (1,3,12) else 2.1)*smooth(304,242,Z)
    x*=1.-(.021 if i not in (1,2) else .008)*bell(Z-217,36)*smooth(23,63,a)
    y+=front*bell(a-17,14)*bell(Z-234,27)*1.7
    y-=front*bell(a-36,27)*bell(Z-326,8)*1.25
    y+=front*bell(a-34,23)*bell(Z-314,7)*.72
    y+=front*bell(a-34,20)*bell(Z-297,5)*.78
    y-=front*bell(a-46,19)*bell(Z-287,12)*.93
    y-=front*bell(a-29,23)*bell(Z-201,23)*1.06
    z-=front*bell(a-22,11)*bell(Z-232,12)*(.48 if i in (1,3) else .26)
    # The masseter rounds into the underjaw instead of ending at a
    # hard vertical plane. Keep the under-ear silhouette behind the helix.
    cheek_plane=front*bell(a-54,24)*bell(Z-272,24)
    bite=bell(a-65,22)*bell(Z-235,26)*smooth(12,-57,Y)
    x+=sign*((.52+.82*(i%4)/3)*cheek_plane+(.38+1.35*(i%5)/4)*bite)
    y-=cheek_plane*(.74+.25*(i%3))
    x-=sign*bell(Z-220,22)*bell(a-59,22)*1.16
    # Round the contact plane below the ear, leaving head rotation free.
    x-=sign*bell(Z-239,27)*bell(a-72,22)*bell(Y+41,31)*2.2
    # Small differences in the lip roll and corner height survive
    # subdivision. Warp the lining with the same oral landmarks.
    corner=front*bell(a-22,9)*bell(Z-230,12)
    z+=corner*(.31+.48*sin(1.8*i)+.31*sign*cos(i*.64))
    y-=front*bell(a,17)*bell(Z-222,5)*(.32+.51*(i%3)/2.)
    # Keep the upper helix a little closer to the skull.
    x-=sign*3.35*smooth(80,96,a)*smooth(-56,-20,Y)*bell(Z-306,35)
    return Vector((x,y,z))

def fade_lid(idx,X,Y,Z):
    # Per-vertex path in mm. The upper lid travels over the cornea, the lower
    # rises only slightly. Both meet on the same curve at full closure.
    a=abs(X)
    gate=smooth(15,21,a)*smooth(57,50,a)*smooth(-102,-116,Y)
    gate*=smooth(322,315,Z)*smooth(293,302,Z)
    goal=305.74+.060*(a-34)+.007*(a-34)**2
    target=shape(idx,X,Y,goal).z
    return (target-shape(idx,X,Y,Z).z)*gate,-gate*(.76+1.14*smooth(305,312,Z))

def paint_skin(idx,skin,x,y,z,sets):
    a=abs(x); front=smooth(-55,-109,y)
    c=rgb(skin)
    if sets.intersection({3,4}):
        concha=bell(z-283,17)*bell(a-84,9)
        fold=bell(z-289,11)*bell(a-89,6)
        rim=bell(a-95,5)*bell(z-296,21)
        ear=color(c,0x7c3730,.18+.34*concha+.18*fold)
        return color(ear,0xffccaa,.22*rim)
    f=c*.981
    f=color(f,0xffd6b8, .145*bell(x,54)*bell(z-342,41))
    f=color(f,0xc35349, .149*bell(a-45,27)*bell(z-279,19))
    f=color(f,0x7f493e, .169*bell(a-34,20)*bell(z-307,18))
    f=color(f,0x633126, .27*bell(a-36,19)*bell(z-315,6))
    f=color(f,0x73342c, .185*bell(a-33,18)*bell(z-300,2.8))
    f=color(f,0xb6544d, .117*bell(a-40,27)*bell(z-297,5))
    f=color(f,0xa35d45, .121*bell(a-24,6)*bell(z-263,18))
    f=color(f,0x744a41, .09*bell(a-42,33)*bell(z-222,31))
    f=color(f,0xb5594a, .17*bell(x,17)*bell(z-268,12))
    f=color(f,0x8f4b39,.25*bell(a-17,5)*bell(z-261,6))
    f=color(f,0x472321,bell(a-11,4.7)*bell(z-264,3.7)*smooth(-157,-145,y)*.88)
    f=color(f,0x643d31,.18*bell(x,17)*bell(z-212,4))
    f=color(f,0x956c59,.13*bell(a-42,23)*bell(z-214,22))
    # Soft cast shadows and planes also survive the court's diffuse fill.
    f=color(f,0x783f38,.20*smooth(338,383,z))
    f=color(f,0x703931,.21*bell(a-27,20)*bell(z-319,8))
    f=color(f,0xfbd5b8,.16*bell(a-47,18)*bell(z-288,8))
    f=color(f,0x955042,.19*bell(a-13,6)*bell(z-289,16))
    f=color(f,0xffdbbd,.20*bell(x,6)*bell(z-286,21))
    f=color(f,0x864838,.21*bell(a-22,6)*bell(z-233,6))
    f=color(f,0x795246,.19*bell(a-50,22)*bell(z-230,29))
    f=color(f,0x70392f,.34*bell(a-15,9)*bell(z-265,5))
    f=color(f,0xf7c3a7,.25*bell(x,7)*bell(z-274,5))
    f=color(f,0x833d35,.23*bell(x,15)*bell(z-256,4))
    f=color(f,0x9b6953,.21*bell(x,24)*bell(z-212,6))
    crease=318-.020*(a-38)**2
    f=color(f,0x5d342d,.69*bell(z-crease,1.47)*bell(a-36,16))
    f=color(f,0xf5c29b,.25*bell(z-crease+2.8,1.52)*bell(a-36,15))
    # Cupid's bow and vermilion, darkening only the recessed oral fissure.
    dy=z-(229.4+.75*bell(a-9,6)-.7*smooth(12,25,a))
    lip_t=smooth(27,20,a)*smooth(11.8,7.2,abs(dy)/(1-.45*smooth(10,25,a)))
    if lip_t:
        lip=0x8f433d if dy>.06 else 0xbf6861
        weight=.74 if idx==3 else .70
        f=color(f,lip,weight*lip_t)
        f=color(f,0x421f20,.86*lip_t*bell(dy,1.35))
        f=color(f,0xffbcaa,.38*lip_t*bell(dy+6.5,1.9)*bell(a-7,9))
    f=color(f,0x8c4a40,.18*bell(a-32,7)*bell(z-232,7))
    f=color(f,0xffdec2,.19*bell(a-3,4)*bell(z-267,5))
    f=color(f,0x614539,.132*bell(a-58,21)*bell(z-242,18))
    f=color(f,0x965c50,.12*bell(a-9,7)*bell(z-251,8))
    if 7 in sets and y>-139 and abs(dy)<14: f=rgb(0x391c22)
    shaded=color(c,f,front)
    return shaded*(1-.18*smooth(221,173,z)*(1-.82*front)-.045*smooth(58,83,a))

def build_skin(p,idx,skin):
    vset={}
    for region,*poly in polygons:
        for i in poly: vset.setdefault(i,set()).add(region)
    index={}
    p.jaw=[]
    p.raw=[]
    for i,areas in vset.items():
        x,y,z=neutral[i]
        p.raw.append((x,y,z))
        xyz=shape(idx,x,y,z)
        index[i]=p.point(xyz,paint_skin(idx,skin,x,y,z,areas),*fade_lid(idx,x,y,z))
        # The upper and lower lip loops are less than 0.2 mm apart.
        # Their face sets, rather than a height test, select the moving lip.
        roll=smooth(250,204,z)
        mouth=smooth(31,14,abs(x))*smooth(-112,-134,y)*bell(z-230,14)
        lower=float(24 in areas and 33 not in areas)
        jaw=mix(roll,lower,mouth)*smooth(-15,-108,y)
        p.jaw.append(jaw)
    p.faces=[tuple(index[i] for i in f[1:]) for f in polygons]
    # Turn the open neck border inwards, past the moving jersey's neck.
    edges=set()
    for face in p.faces:
        for a,b in zip(face,face[1:]+face[:1]):
            if (b,a) in edges: edges.remove((b,a))
            else: edges.add((a,b))
    border={}
    for a,b in edges:
        if p.v[a][2]>5 or p.v[b][2]>5: continue
        for key in (a,b):
            if key not in border:
                x,y,z=p.v[key]
                border[key]=p.point((x*.68,y*.60,min(z+3,-30)),rgb(skin)*.75)
        p.faces.append((b,a,border[a],border[b]))
    p.jaw.extend([0.]*(len(p.v)-len(p.jaw)))
    return BVHTree.FromPolygons(p.v,p.faces)

def make_eyes(parts,i,side):
    # A curved sclera behind the open palpebral fissure. The iris has a
    # limbal ring, brown radial fibres and a separate corneal catchlight.
    def eye(x,z,offset=0):
        y=-128.5+.156*(x-35)+(.041 if x>35 else .051)*(x-35)**2+.067*(z-308.8)**2-offset
        return shape(i,x*side,y,z)
    center=35.12+.14*(i%3);h=309.54
    apex=eye(center,h)
    def sclera(u,v):
        x=18+35*u;z=299+18*v
        c=color(0xd4cac0,0x934e42,.96*(2*u-1)**2)
        pt=eye(x,z)
        # Metric UVs let a single corneal surface carry the moving iris.
        return pt,c*(1-.43*smooth(307,314,z)-.20*smooth(306,300,z)),(apex.x-pt.x)*1.043,pt.z-apex.z
    parts[WHITE].grid(18,12,sclera,side<0)
    def disk(u,v):
        k=round(v*5)
        r=(.02,3.21,3.50,5.34,6.5,7.19)[k]
        x=center+r*cos(2*pi*u);z=h+r*sin(2*pi*u)
        c=rgb((0x100d14,0x130e12,0x482c26,0x71432b,0x341f1d,0x1e191e)[k])
        c*=.97+.14*cos(2*pi*u*9)-.31*sin(2*pi*u)
        return eye(x,z,.29+.28*bell(r,5)),c
    parts[IRIS].grid(20,5,disk,side>0,True)
    for dx,dz,r in [(-2.61,2.1,1.24),(2.08,-2.7,.56)]:
        def gleam(u,v):
            a=2*pi*u
            x=center+dx*side+r*(.01+v)*cos(a);z=h+dz+r*(.01+v)*sin(a)
            return eye(x,z,.83),0xfffeeb if r>.5 else 0xe0cbac
        parts[SPARK].grid(8,1,gleam,side>0,True)
    # The lash line sits directly on a full edge loop from the sculpt.
    guides=[1850,2504,1836,1837,2401,1838,1839,1840,1841,2744]
    def rim(u,v):
        x,y,z=neutral[guides[round(u*(len(guides)-1))]]
        dz=(v-.67)*(.26+1.24*sin(pi*u)**.54)
        pt=shape(i,x*side,y-.47,z+dz)
        return pt,color(0x301e21,0x6d3833,.36*v),*fade_lid(i,x,y,z)
    parts[LASH].grid(len(guides)-1,1,rim,side<0)

def mouth_lining(parts,i):
    # A curved lining behind both lip loops closes the cavity on exhalation.
    def lining(u,v):
        x=(u-.5)*55
        t=(v-.5)*2
        pt=shape(i,x,-137.3+.023*x*x,229+11*t)
        tint=color(0x271019,0x9c4946,.66*bell(t+.55,.21)*bell(x,15))
        return pt,tint
    parts[LIPS].grid(16,8,lining)
    # Small upper incisors and canines on a dental arch. Their incisal
    # edges catch a little reflected light, fading towards the corners.
    for side in (-1,1):
        for k,(start,end) in enumerate(((.035,8.45),(8.52,14.75),(14.84,20.3))):
            def crown(u,v):
                d=2*u-1
                x=side*mix(start,end,u)
                z=226.69+.49*d**4+.45*k+5.9*v+.3*sin(i*3+x*.43)
                y=-141.32+.025*x*x+.58*d*d+.36*(v-.33)**2
                ivory=color(0xdec8af,0x854c47,.18+.11*v)
                tone=(.87-.13*d**4-.24*v-.28*(x/20)**2)
                return shape(i,x,y,z),ivory*tone,u,1.+v
            parts[LIPS].grid(6,3,crown,side<0)

def brows(parts,idx,side,bvh):
    # Conform each eyebrow to the individual forehead, not to a plane.
    def patch(u,v):
        x=side*(13+40.5*u+1.35*v*(1-u))
        center=53.22+profiles[idx][4]+3.42*sin(pi*.79*u)-2.23*u**3+.44*side
        center+=(2.08 if idx in (0,3,8,9) else .76)*(2*u-1)
        center+=.55*sin(pi*u*2+.2*idx)+.81*side*sin(pi*u)
        height=(7.08 if idx==3 else 6.48)*(.75+.32*sin(pi*u)-.68*u**3)
        z=center+height*(v-.52)
        hit=bvh.ray_cast(Vector((x,-180,z)),Vector((0,1,0)))[0]
        y=hit.y-.95 if hit is not None else -90
        c=color(0x251b1e,0xbf8c72,.56*(2*v-1)**2+.42*u**7+.62*(1-u)**5+.069*sin(87*u-4*v))
        return (x,y-.36*sin(pi*v),z),c
    parts[LASH].grid(21,4,patch,side<0)

def glasses(frame,i):
    tall=i==2
    w,h,center,cz=(25.5,18.35,33.1,39.8) if tall else (25.35,17.8,32.5,39.1)
    ink=0x1a1920 if tall else 0x302225
    def depth(x,z):
        return -104.7+.00307*x*x-.108*(z-41)
    for side in (-1,1):
        path=[]
        n=60
        for k in range(n):
            a=2*pi*k/n
            def curve(x):
                return (1 if x>0 else -1)*abs(x)**(.71 if tall else .86)
            x=center+w*curve(cos(a))*(1+.084*sin(a))
            z=cz+h*curve(sin(a))+(x-center)*.025
            path.append((side*x,depth(x,z),z))
        frame.tube(path,lambda t:(1.23 if tall else 1.06)+.38*sin(2*pi*t),ink,8,True)
        # Bridge supports, soft nose pads and the metal hinge pins.
        frame.tube([(side*8.8,-105.8,40),(side*9.6,-103.8,39),(side*10,-101,36)],.72,0x998579,6)
        frame.tube([(side*10,-101,40),(side*10.1,-101,38),(side*11,-100,34),
                    (side*11.4,-99,32)],lambda t:.78+1.18*sin(t*pi),0xb88f77,8)
        frame.tube([(side*62,-95,43),(side*62,-95,47)],.92,0xa8b3c9,8)
        end=path[0]
        points=[end,(side*61.4,-94.5,45.3),(side*65,-91,46.7),
                (side*69,-80,47.6),(side*73.8,-49,47.6),(side*75.1,-27,46.5),
                (side*76,-16,45.5),(side*76.5,-7,41),(side*76,-1,26)]
        frame.tube(points,lambda t:1.58+.55*cos(pi*t*2),ink,6)
        frame.tube([(side*58.6,-97.95,45.1),(side*61,-96.81,45.4)],.66,0xb2b4b7,5)
    line=[]
    for k in range(11):
        x=(k/5-1)*9.3; z=46.35+3.7*(1-(x/9.3)**2)
        line.append((x,depth(x,z)-.2,z))
    frame.tube(line,1.43,ink,7)

def sculpt(idx,skin,coll):
    from hairstyles import haircut
    parts={k:Component(k) for k in range(FACE,CAP+1)}
    bvh=build_skin(parts[FACE],idx,skin)
    for s in (-1,1):
        make_eyes(parts,idx,s)
    mouth_lining(parts,idx)
    if idx in (1,2,17,21): glasses(parts[RIM],idx)
    haircut(parts,idx)
    bake_shadows(parts)
    objects=[]
    for comp in parts.values():
        ob=comp.build(idx,coll)
        if not ob:continue
        if comp.k==FACE:
            from complexion import bind
            attr(ob.data,'Jaw','FLOAT',comp.jaw)
            bind(ob,idx,comp.raw,skin)
        if comp.k==WHITE:ob['metric_eyes']=True
        objects.append(ob)
    return objects

def bake_shadows(parts):
    """Bake local occlusion from this player's sculpt, fringe and frames."""
    skin=parts[FACE]
    vertices=[]; faces=[]
    for region in (FACE,HAIR,CAP,RIM):
        comp=parts[region]
        start=len(vertices)
        vertices.extend(comp.v)
        faces.extend(tuple(start+j for j in f) for f in comp.faces)
    tree=BVHTree.FromPolygons(vertices,faces)
    normals=[Vector((0,0,0)) for _ in skin.v]
    adjacent=[set() for _ in skin.v]
    for f in skin.faces:
        a,b,c=(skin.v[j] for j in f[:3])
        normal=(b-a).cross(c-a).normalized()
        for j in f:
            normals[j]+=normal
            adjacent[j].update(f)
    # Cosine-weighted hemisphere samples and short rays keep this local.
    directions=[]
    for k in range(22):
        r=sqrt((k+.5)/22)
        directions.append(Vector((r*cos(2.39996*k),r*sin(2.39996*k),sqrt(1-r*r))))
    occlusion=[]
    for p,n in zip(skin.v,normals):
        if n.length_squared<.00001 or p.z>118 or p.y>31:
            occlusion.append(0.)
            continue
        n.normalize()
        basis=n.to_track_quat('Z','Y')
        start=p+n*.36
        amount=0.
        for d in directions:
            ray=basis @ d
            dist=tree.ray_cast(start,ray,27.)[3]
            if dist is not None:amount+=(1.-dist/27.)*(1.+.42*ray.z)
        occlusion.append(min(.82,amount/len(directions)))
    for j,around in enumerate(adjacent):
        ao=mix(occlusion[j],sum(occlusion[k] for k in around)/max(1,len(around)),.52)
        skin.c[j]*=Vector((1.-.39*ao,1.-.493*ao,1.-.51*ao))
