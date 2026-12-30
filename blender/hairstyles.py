"""Layered scalp loft, overlapping locks and individually varied flyaways."""
from mesh_tools import *
from random import Random
from math import atan2, hypot
from mathutils.bvhtree import BVHTree

# Cut, hue, crown height, side volume, fringe, horizontal sweep.
cuts=[
    ('split', 0x211b17,131,87,76, .075), # 7 / loose centre part
    ('crew',  0x211e1d,111,81,91,-.14),  # 12 / close clip
    ('part',  0x191818,122,82,85, .50),  # 3 / swept side part
    ('spike', 0x171718,119,80,87,-.31),  # 9 / lifted athletic crop
    ('wave',  0x1c1b22,129,86,75, .35),  # 11 / loose curls
    ('swept', 0x30201d,124,85,80,-.84),
    ('part',  0x281c24,120,83,83,-.48),
    ('quiff', 0x4c2b21,133,83,88, .43),
    ('crew',  0x17171e,112,81,96, .21),
    ('wave',  0x171723,128,87,69,-.54),
    ('split', 0x1d1c29,127,87,67, .23),
    ('spike', 0x2b1e25,111,80,94, .53),
    ('crop',  0x271e22,114,82,85, .50),  # 18 / short textured fringe
    ('quiff', 0x201a1e,132,83,82,-.34),
    ('wave',  0x493027,127,84,74,-.65), ('crew',0x171a25,110,81,91,.14),
    ('part',  0x31251e,121,83,82,-.46), ('swept',0x242537,125,85,74,-.72),
    ('spike', 0x402722,116,81,84, .48), ('split',0x362724,126,87,73,-.09),
    ('crop',  0x292738,114,82,87,-.75), ('wave',0x412822,123,84,78,-.54),
    ('crew',  0x171219,112,82,88,-.21), ('split',0x291d20,128,85,76,-.23),
    ('quiff', 0x37281d,132,82,89,-.51), ('part',0x412824,126,85,77,.42),
]

def lay_lock(locks,cols,segments,guide):
    """Round guide changes on the cranium without adding more polygons.
    Smooth each longitudinal strand separately to preserve the tapered edge.
    """
    start=len(locks.v)
    locks.grid(cols,segments,guide,True)
    stride=cols+1
    for blend in (.51,.31):
        before=locks.v[start:]
        for j in range(stride,len(before)-stride):
            mid=(before[j-stride]+before[j+stride])*.5
            locks.v[start+j]=before[j].lerp(mid,blend)

def short_cut(locks,kind,dark,sweep,origin,surface,loft,bounds,r):
    """Clip the sides against the scalp. Lay the crown in overlapping rows,
    then turn the front tufts up and away from the forehead on a spiked cut.
    """
    buzz=kind=='crew'
    spikes=kind=='spike'
    def tuft(a,border,layer,fringe):
        front=bell(a,.88)
        side=1 if a>.12 else -1
        wave=sin(7*a+.4)+.4*cos(13*a)
        tilt=sweep*(.7 if not buzz else .21)+.125*wave
        ph=r(-1.,1.)
        if fringe:
            end=border+r(-.052,.076)
            start=end-r(.29,.54)
        else:
            start=r(.044,.61)
            end=min(start+r(.43,.94),border-.024)
        height=(2.4 if buzz else 7.5)*r(.53,1.15)
        if layer:height*=1.32
        if buzz:
            start=max(.03,end-r(.2,.52))
            end=min(border-.022,end)
        # Keep the underlayer lying forward. Combing the outer tufts back
        # lifts only the crest; the first row still covers the hairline.
        turned=spikes and fringe and layer>0 and r(0.,1.)<.78
        if turned:
            start=border-r(.067,.21)
            end=start-r(.22,.41)
        rise=r(7.,17.)*(.53+.47*front) if turned else 0.
        curl=r(-.108,.12)
        if spikes:curl+=.073*wave
        width=(r(.018,.051) if layer==1 else r(.052,.092))
        if layer==2:width=r(.0026,.011)
        if fringe:
            width*=.68 if turned else .72
        if turned and layer==1:width*=.71
        if buzz:
            width*=.209
            height*=.54
        tint=dark*r(.82,1.36)
        def lock(u,t):
            edge=u*2-1
            bow=sin(pi*t)
            wt=width*(1.1+.19*bow)*(1.-.991*t**1.31)
            if not buzz and layer==0:wt*=1.-.79*t*t
            b=mix(start,end,t)
            angle=a+tilt*(t-1.)*front+curl*bow+wt*edge
            if turned:
                angle+=front*(.26*side+.19*ph)*t*t
            if not buzz and layer==0:b-=front*.048*t**2
            d,dist=surface(angle,b)
            lofted=loft(angle,b)
            h=height*(.66+.34*bow)-(.85*height+2.)*(1.-t)**3
            h-=(1.32 if layer==0 else .36)*edge*edge*(1.-t*t)
            # Let the wide foundation disappear under the fine outer locks.
            if not buzz and layer==0:
                h-=4.9*t**3
            h*=1.-.73*smooth(1.02,1.46,b)
            if buzz:h-=.08*t**2+.03
            if turned:
                # Keep the root under the forelock when combing back.
                h+=rise*.53*t*t-6.8*(1.-t)**2
            p=origin+d*(dist+lofted+h)
            if turned:
                p.z+=rise*(.37*t+.63*t**1.62)
                p.x+=front*(ph*7.+side*11.)*t*t
                p.x-=front*side*4.5*bow
                p.y-=front*(5.+2.*ph)*bow
            elif spikes:
                p.z+=front*(-1.72+4.65*ph)*t*t
                p.x+=front*ph*7*t*t
            elif not buzz:
                p.z-=front*(4.6+3.5*ph)*t*t
                p.x+=front*ph*4*t*t
            c=tint*(.81+.25*bow-.07*edge**2)
            if abs(p.x)>65 and p.z<85:
                fade=smooth(85,46,p.z)*smooth(62,75,abs(p.x))
                xmax=74.+.12*(p.z-45)
                p.x=mix(p.x,clamp(p.x,-xmax,xmax),fade)
            return p,c,u+(2 if buzz else 0),t
        lay_lock(locks,(3,2,1)[layer],(9,7,5)[layer],lock)
    for layer,around,fringe in ((0,68,24),(1,66,36),(2,86,64)):
        for k in range(around+fringe):
            is_front=k>=around
            a=r(-1.02,1.02) if is_front else mix(-pi,pi,(k+r(.05,.95))/around)
            border=bounds[round(a*96/(2*pi))%96]
            if abs(a)<1.56:
                border=min(border,1.19+.34*smooth(.8,1.56,abs(a)))
            tuft(a,border,layer,is_front)
    # Add a ragged crest above the main comb, off-centre, with an arched
    # silhouette and sparse separated tips. Each row is rooted in the crown.
    if spikes:
        for j in range(66):
            x=r(-55.,54.)
            tilt=1. if x>9 else -1.
            h=r(8.,22.)*(1.-.39*abs(x)/56.)
            lean=r(3.,17.)*tilt+r(-5.,5.)
            width=r(.24,1.07) if j>=24 else r(1.15,2.52)
            tint=dark*r(.89,1.34)
            depth=r(-63.,-18.)
            angle=atan2(x,-depth)
            arc=atan2(hypot(x,depth),104.)
            d,dist=surface(angle,arc)
            x,depth,z=origin+d*(dist+loft(angle,arc)*.94)
            bend=r(-9.,7.)
            def crest(u,t):
                edge=2*u-1
                bow=sin(pi*t)
                px=x+lean*t-tilt*3.2*bow+edge*width*(1.-.99*t**1.19)
                py=depth-14.*t+bend*bow
                pz=z+h*t+7.1*bow-5.*(1.-t)**2-.85*edge*edge
                return (px,py,pz),tint*(.8+.31*bow),u,t
            lay_lock(locks,2 if j<24 else 1,5,crest)
    for j in range(135):
        a=r(.936,1.25)*(1 if j%2 else -1) if j>=91 else r(-1.,1.)
        border=bounds[round(a*96/(2*pi))%96]
        root=border-r(.172,.218) if j>=91 else border-r(.092,.131)
        width=r(.002,.005)
        length=r(.127,.177) if j>=91 else r(.085,.129)
        skew=r(-.035,.026)+.026*sweep
        col=color(dark,0x9c694f,r(.13,.44))
        def taper(u,t):
            angle=a+skew*t+width*(2*u-1)*(1.-t*.94)
            d,dist=surface(angle,root+length*t)
            return origin+d*(dist+.47+(2.28 if j>=91 else 1.54)*sin(t*pi)),col,u,t
        locks.grid(1,3,taper,True)

def haircut(parts,i):
    """Comb a dense, short taper and three levels of rooted fibre ribbons.
    Distances are millimetres before the head socket's final correction.
    """
    kind,base,high,rx,fringe,sweep=cuts[i]
    rng=Random(77+418*i)
    r=rng.uniform
    parted=kind in ('split','part')
    cropped=kind in ('crew','crop','spike')
    scalp=parts[CAP];locks=parts[HAIR]
    skin=parts[FACE]
    skull=BVHTree.FromPolygons(skin.v,skin.faces)
    origin=Vector((0,0,41))
    dark=rgb(base).lerp(rgb(0x221f1c),.24)
    def signed(t):return (t+pi)%(2*pi)-pi
    def line(a):
        x=signed(a); w=abs(x)
        z=max(fringe,67)+2.1*sin(8*x+i)+1.1*cos(17*x+i)-6*w
        if parted:
            z+=(33 if kind=='split' else 28)*bell(x-sweep,.28)
            z-=5*bell(abs(x-sweep)-.46,.18)
        elif cropped:
            z+=2.3*cos(x*5+.4*i)+1.1*sin(14*x)
        elif kind=='swept':
            z+=20*bell(x+.49*(1 if sweep>0 else -1),.32)
        elif kind=='wave':
            z+=6*sin(x*8+.9)
        elif kind=='quiff':
            z=104-7*w+4*sin(5*x)-6*bell(x+.33,.22)
        # Peak is above the ear. The little forward cusp forms the sideburn.
        side=54+5*bell(w-1.55,.29)-9*bell(w-1.06,.12)
        return mix(max(z,64),side,smooth(.68,1.17,w))-52*smooth(1.62,2.66,w)
    def surface(a,b):
        d=Vector((sin(a)*sin(b),-cos(a)*sin(b),cos(b)))
        dist=skull.ray_cast(origin,d)[3] or 82
        # Use cranium behind pinnae, never their free edge.
        ear=smooth(1.14,1.33,abs(signed(a)))*smooth(2.,1.75,abs(signed(a)))*smooth(1.46,1.52,b)
        dist=mix(dist,min(dist,74.-6*(b-1.34)),ear)
        return d,dist
    def loft(a,b):
        x=signed(a); w=abs(x)
        top=smooth(1.52,.24,b)
        front=bell(x,1.06)*bell(b-.91,.45)
        volume=mix(max(2,rx-80),high-106,top)
        if cropped:return max(1.,volume*(1.-.74*smooth(1.,1.51,b)))
        volume+=front*(11+2.7*sin(4*x+.4*i)+1.5*cos(7*x))
        if parted:
            volume-=bell(x-sweep,.105)*smooth(.14,.6,b)*7.5
            volume+=front*bell(abs(x-sweep)-.35,.27)*6.6
        elif kind=='swept':volume+=front*bell(x+.25,.56)*6
        elif kind=='quiff':volume+=front*(2+3*bell(x-.28,.32))
        elif kind=='wave':volume+=front*3.9*sin(9*x+5*b)+top*2.2*cos(9*x+7*b)*smooth(.12,.53,b)
        volume*=1-.78*smooth(1.07,1.71,b)
        return max(1.,volume)
    def point(a,b,h=0.):
        d,dist=surface(a,b)
        return origin+d*(dist+loft(a,b)+h)
    def limit(a,z):
        lo,hi=.35,2.53
        for step in range(9):
            mid=(lo+hi)*.5
            if point(a,mid).z>z:lo=mid
            else:hi=mid
        return (lo+hi)*.5
    # Continuous close-cropped underlayer and a softly graded scalp at temples.
    # The front is recessed behind the fringe so its silhouette stays feathered.
    bounds=[]
    for j in range(96):
        a=j*2*pi/96; w=abs(signed(a))
        side=36+8*bell(w-1.55,.21)-14*bell(w-1.17,.145)-49*smooth(1.56,2.56,w)
        lower=mix(line(a)+(4. if kind=='crew' else 9. if cropped else 14.),side,smooth(.76,1.13,w))
        bounds.append(limit(a,lower+1.1*sin(37*a)+.64*sin(71*a)))
    def cap(u,v):
        a=u*2*pi
        b=bounds[round(u*96)]*(1-.999*v)
        d,dist=surface(a,b)
        w=abs(signed(a)); temple=smooth(.75,1.12,w)
        volume=loft(a,b)
        offset=mix(-1.21 if cropped else -.93,volume*.96,smooth(0.,mix(.095,.31,temple),v))
        offset+=temple*1.51*bell(v-.102,.082)
        c=dark*(.69+.18*v+.071*sin(51*a)+.05*cos(72*a+v))
        if kind=='crew':
            c=dark*(1.04+.114*sin(51*a)+.082*cos(85*a+v))
        c=color(c,0xb47b5e,temple*.73*(1.-smooth(-.035,.22,v)))
        return origin+d*(dist+offset),c,u,v
    scalp.grid(96,15,cap,wrap=True)

    if cropped:
        short_cut(locks,kind,dark,sweep,origin,surface,loft,bounds,r)
        return

    def lock(a,layer,fore=False):
        x=signed(a); w=abs(x)
        s=1 if x>(sweep if parted else 0) else -1
        front=bell(x,1.04)
        # Three scales share the underlying comb direction. Broad curved locks
        # supply coverage, narrower locks interrupt tips and individual fibres
        # break up the silhouette only where the camera can resolve them.
        lower=line(a)+(7.2,.35,-1.4)[layer]+r(-5,6)
        if fore:lower-=r(.2,3.1)
        if kind=='quiff':
            lower+=front*(4.6*cos(5*x+.67)-2.3*sin(11*x))
        elif parted:
            lower+=front*(5.3*sin(5.7*x-i*.39)+3.4*cos(12*x))
        else:
            lower+=front*(3.3*sin(5*x+.61*i)+2.*cos(8*x))
        lower+=front*(2.9*sin(9*x+1.55*i)+1.8*sin(22*x+.84*i))
        b1=limit(a,lower)
        b0=(r(.012,.20),r(.19,.53),r(.31,.66))[layer]
        if fore:b0=r(.47,.73)
        b0=min(b0,b1*.66)
        ph=r(-1,1)
        if parted:
            flow=(x-sweep)*.72*front-s*.22*(1-front)
        else:
            flow=sweep*.94*front-s*.26*(1-front)
        if fore:flow*=.83
        if kind=='quiff':
            flow*=1.35
            b0*=.69
        half=(.092,.032,.0058)[layer]*r(.76,1.23)
        if fore:half*=.72
        height=(2.7,4.55,5.75)[layer]+r(-1.6,2.6)+front*2.8
        tint=r(.87,1.16)+(.0,.037,.14)[layer]
        bow=r(.10,.23); tip=r(-.079,.079)
        bend=r(-.078,.078)
        def wave(u,t):
            d=u*2-1; arc=sin(pi*t)
            theta=a-flow*(1-t)**1.24+bend*arc+tip*t**3
            if parted:
                theta-=s*bow*arc*front
                theta+=.086*sin(2*pi*t+.33*ph)*front
            elif kind=='quiff':
                theta+=.17*arc*front-.06*sin(2*pi*t)*front
            else:
                theta+=.055*sin(pi*t*1.7+ph*.25)*front
            if kind=='split':theta+=s*.063*sin(2*pi*t)*front
            elif kind=='wave':theta+=.129*sin(2.41*pi*t+ph*.76)*(.47+.53*front)
            # Asymmetric vane with a stable tapered root inside the base.
            width=half*(1.21+.24*arc)*(1-.992*t**1.39)
            theta+=d*width
            b=mix(b0,b1,t)+d*.012*ph*arc
            h=height*(.42+.58*arc)+.65*sin(5*t+ph*1.7)
            h-=(.89,.46,.05)[layer]*d*d*(1-t**3)
            h-=(height+6)*(1-t)**2.78
            h-=(4.8,1.32,.6)[layer]*t**4
            h*=1-.62*smooth(.99,1.44,w)*smooth(.55,.92,t)
            p=point(theta,b,h)
            # Short tapered tufts interrupt the smooth cranial outline.
            if layer:
                p.z+=arc*front*(3+ph*4)*smooth(.18,.64,b)
                p.x+=ph*arc*front*3.8
            if kind=='quiff':
                p.z+=front*arc*(6.8+ph*3.7)
                p.x+=front*arc*8.
            if kind=='wave':
                p.z+=arc*(8.1+10.*ph)*smooth(.21,.66,b)+6.2*sin(3*pi*t+ph)*front
                p.x+=7.3*sin(3.5*pi*t+ph)*arc
            if kind=='split':
                p.z+=front*arc*(4.7+3.*ph)*smooth(.26,.76,b)
                p.x+=s*front*(arc*4.3+bell(x-sweep,.26)*4.6*t*t)
                p.z+=front*bell(x-sweep,.29)*4.2*t*t
            if abs(p.x)>66 and p.z<86:
                blend=smooth(86,48,p.z)*smooth(62,75,abs(p.x))
                xmax=74.5+.116*(p.z-49)+.5*ph
                p.x=mix(p.x,clamp(p.x,-xmax,xmax),blend)
            if p.y<-61 and abs(p.x)<60 and p.z<68:
                p.z=68+(p.z-68)*.46+ph*.7
            sheen=bell(b-(.83+.057*ph+.12*sin(3*theta)),.19)
            m=tint*(.78+.28*arc-.113*d*d-.177*t**5)
            col=dark*m+Vector((11,11,12))*sheen*(1-d*d*.42)
            return p,col,u,t
        lay_lock(locks,(3,2,1)[layer],(10,7,6)[layer],wave)
    for level,(around,bangs) in enumerate(((58,16),(56,34),(43,47))):
        for j in range(around):
            lock((j+r(-.22,.22))*2*pi/around,level)
        for j in range(bangs):
            lock(mix(-1.13,1.13,(j+r(.04,.96))/bangs),level,True)
    # Fine, short baby hairs soften the boundary between scalp and temple.
    # Their roots tuck under the cap and their tips end on the face surface.
    for j in range(148):
        # The short hairs around the ear follow the taper, instead of
        # terminating on a single straight sideburn edge.
        temple=j>=96
        a=r(.956,1.225)*(1 if j%2 else -1) if temple else r(-1.045,1.045)
        b=bounds[round(a*96/(2*pi))%96]
        lean=(r(-.036,.012) if temple else r(-.015,.09))*(1 if a>0 else -1)
        length=r(.118,.182) if temple else r(.059,.131)
        width=r(.0044,.0091) if temple else r(.0018,.0049)
        shade=color(dark,0xba7a56,r(.24,.50) if temple else r(.09,.38))
        def taper(u,t):
            theta=a+lean*t+.008*sin(pi*t)+(2*u-1)*width*(1.-.94*t)
            root=b-(.192 if temple else .067)
            d,dist=surface(theta,root+length*t)
            return origin+d*(dist+.42+(2.3 if temple else 1.92)*sin(pi*t)),shade*(1.+.19*t),u,t
        locks.grid(1,3,taper,True)
    # Fine loose tips, planted in the crown and combed into the principal flow.
    for j in range(102):
        a=r(-1.48,1.48)
        b=r(.38,.88)
        along=r(.22,.43)
        curl=r(-.085,.085)
        length=r(5.,12.)
        ca=(sweep if not parted else (a-sweep))*.27
        def loose(u,t):
            theta=a+ca*t+curl*sin(pi*t)+(u-.5)*.0036*(1.-.92*t)
            h=-2.+length*sin(.81*pi*t)*.86+2*t
            return point(theta,b+along*t,h),dark*(.89+.52*t),u,t
        locks.grid(1,5,loose,True)
