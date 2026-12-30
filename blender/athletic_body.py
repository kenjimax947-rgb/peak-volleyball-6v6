"""Build a continuous, skinned match shirt and anatomical arms in rest space.
The lower kit uses a fitted shoe last and articulated knee protection.
Coordinates are in metres, Y up, -Z forward. No web runtime is involved.
"""
from mathutils import Vector
from math import sin,cos,pi,atan2
from mesh_tools import RIG, smooth, clamp, bell, mix, bez
import json,gzip

HAND=json.loads(gzip.decompress((RIG/'hand.json.gz').read_bytes()))
WHITE=Vector((.94,.97,.985))
BLUE=Vector((.065,.305,.74))
DARK=Vector((.047,.152,.333))
SEA=Vector((.215,.762,.912))
NAVY=Vector((.076,.129,.225))

class Kit:
    def __init__(self,source,rest):
        self.rest=rest
        self.inv=[a.inverted() for a in rest]
        self.old=source['geo']
        self.number=source['number']
        self.data={k:[] for k in ('bones','tex','uv','color','index','seams')}
        self.local=[]
        self.blends={}
        self.offset={b:self.old['bones'].index(b) for b in set(self.old['bones'])}
        self.skin=Vector([c/255. for c in bytes.fromhex('%06x'%json.loads((RIG/'palette.json').read_text())[[7,12,3,9].index(self.number)])])
        self.size={3:.98,7:1.,9:1.012,12:1.024}[self.number]
        self.phase=self.number*3.78

    def point(self,k,p,c,tex=0,uv=(0.,0.),other=None):
        j=len(self.local)
        self.data['bones'].append(k)
        self.data['tex'].append(tex)
        self.data['color'].extend(clamp(a) for a in c)
        self.data['uv'].extend(uv)
        self.local.append(Vector(p))
        if other and other[1]>.0001:self.blends[j]=other
        return j

    def quad(self,a,b,c,d,side=1):
        self.data['index'].extend((a,b,d,a,d,c) if side>0 else (a,d,b,a,c,d))

    def bridge(self,row,next_row,side):
        for i,a in enumerate(row):
            j=(i+1)%len(row)
            self.quad(a,row[j],next_row[i],next_row[j],side)

    def existing(self):
        d=self.old
        # Preserve the sock cuffs, V neck, waist and shorts.
        # Relax the shorts over the pelvis instead of two independent tubes.
        mapping={}
        for i,k in enumerate(d['bones']):
            u=i-self.offset[k]
            if 3<=k<=8 or (k==1 and not 740<=u<972):continue
            if k in (11,14) or (k in (10,13) and 117<=u<329):continue
            if k in (9,12) and u>=self.offset[k+1]-self.offset[k]-78:continue
            p=Vector(d['position'][i*3:i*3+3])
            c=Vector(d['color'][i*3:i*3+3])
            link=None
            if k==1:
                p.x*=.981
                p.z*=1.02
                # The folded underside, ribbed ridge and contrast binding
                # share the same bias. Leave the inner neck socket untouched.
                layer,column=divmod(u-740,29)
                bias=sin(2*pi*column/28+self.phase)
                p.y+=.0017*bias*(1. if layer not in (4,5) else 0.)
                c*=(.68,.86,1.,.94,.68,.49,.83,.99)[layer]
            elif k==0:
                # Carry the same fabric across the fly instead of leaving
                # a dark triangular insert between two independent thighs.
                waist=smooth(-.051,.035,p.y)
                p.z*=1.085-.215*waist
                p.x*=1.104-.202*waist
                p.y-=.003
                c*=1.13-.21*waist+.045*cos(p.x*65)
            elif k in (9,12):
                side=-1 if k==9 else 1
                if u<120:
                    # No hidden thigh above the inner hem can break through
                    # the cloth when a knee lifts or the pelvis rotates.
                    if u>=90:continue
                    ease=1.-.17*smooth(-.266,-.203,p.y)
                    lateral=smooth(.0,.065,p.x*side)
                    medial=smooth(.0,-.04,p.x*side)
                    quad=bell(p.y+.305,.057)*lateral+bell(p.y+.365,.039)*medial
                    p.x*=ease*(1.009+.042*quad)
                    p.z*=ease*(1.015+.055*quad)
                    c*=.83+.167*smooth(-.247,-.309,p.y)
                    c*=1.+.054*quad-.074*bell(p.y+.366,.017)
                elif p.y>-.31:
                    angle=atan2(p.z,p.x*side)
                    root=smooth(-.195,.024,p.y)
                    fold=.031*sin(7*angle+6*p.y+self.phase)+.018*sin(13*angle-13*p.y+.6*side)
                    # Let the upper panels fall inward under the belt. Keep
                    # the trim and the bottom edge on the same crease path.
                    belt=smooth(-.084,.018,p.y)
                    front=smooth(.0,-.08,p.z)
                    fold+=.028*front*sin(5*angle+20*p.y+side)*bell(p.y+.152,.062)
                    p.x*=1.023+fold+.052*root-.209*belt
                    p.z*=1.01+fold-.243*belt
                    p.x-=side*(root*.008+.009*belt)
                    p.y+=.006+.005*cos(angle*3)+.0025*cos(angle*7)
                    c*=.942+fold*2.9+.064*cos(angle)-.194*belt
                    if root>0.:
                        # Move the waist into the pelvis' rest frame before weighting.
                        hip=self.inv[0] @ self.rest[k] @ Vector()
                        aim=self.inv[k] @ (self.rest[0] @ (hip+p))
                        p=p.lerp(aim,.81*root+.19*belt)
                        link=(0,.89*root+.11*belt)
            elif k in (10,13):
                if u<117:
                    c*=.90+.103*bell(p.y+.178,.09)
                    p.z*=1.032
                    # Compress the calf beneath the actual cuff height. The
                    # taller black socks otherwise cut through at the rear.
                    cuff=d['position'][3*(self.offset[k]+407)+1]
                    covered=smooth(cuff+.025,cuff-.027,p.y)
                    p.z*=1.-.145*covered
                    p.x*=1.-.065*covered
            mapping[i]=self.point(k,p,c,d['tex'][i],d['uv'][2*i:2*i+2],link)
        self.legacy=mapping
        for buf,step in (('index',3),('seams',2)):
            for i in range(0,len(d[buf]),step):
                ids=d[buf][i:i+step]
                if all(j in mapping for j in ids):self.data[buf].extend(mapping[j] for j in ids)

    def neck(self):
        # Follow the inside seam of the V down to the suprasternal notch.
        # Two oblique sternomastoid ridges taper into the base of the jaw.
        base=self.offset[1]+856
        previous=[]
        # Closely spaced rings at the trapezius turn out towards the sewn
        # neckline. The V descends much lower in front than at the sides.
        for y,w,f,b in [(0,0,0,0),(.604,.0682,.082,.065),(.607,.0669,.078,.061),
                        (.611,.065,.074,.057),(.616,.0631,.071,.053),
                        (.622,.0609,.069,.050),(.629,.0586,.067,.049),(.637,.0565,.066,.048),
                        (.646,.0549,.065,.046),(.658,.0538,.066,.045),
                        (.669,.0532,.066,.045),(.681,.0531,.066,.044),(.697,.0518,.064,.041),
                        (.710,.048,.060,.036),(.728,.041,.052,.029)]:
            row=[]
            for j in range(56):
                a=2*pi*j/56
                x,z=-cos(a),sin(a)
                if not y:
                    q=3*(base+j//2)
                    p=Vector(self.old['position'][q:q+3])
                    if j%2:p=p.lerp(Vector(self.old['position'][q+3:q+6]),.5)
                    p.x*=.988
                    p.y-=.001
                    p.z*=1.012
                    shade=.771+.087*max(.0,-z)
                else:
                    # Lateral cords emerge from the notch and turn just
                    # below the ear. Model the clavicle in the V opening.
                    slope=.16+.91*smooth(.587,.696,y)
                    face=smooth(.15,-.41,z)
                    scm=bell(abs(x)-slope,.232)*face*bell(y-.648,.058)
                    throat=bell(x,.214)*face*bell(y-.638,.011)
                    collar=bell(y-.608-.009*abs(x),.009)*bell(abs(x)-.62,.235)*face
                    hollow=bell(x,.22)*face*bell(y-.607,.015)
                    r=(.0038*scm+.0032*throat+.0020*collar-.0017*hollow)*smooth(.602,.617,y)
                    inner=.042*smooth(.626,.601,y)*face*bell(x,.381)
                    # Follow the measured height of the neck binding rather
                    # than crossing it at the two ends of the V.
                    q=3*(base+j//2)
                    first=self.old['position'][q+1]-.001
                    if j%2:first=.5*(first+self.old['position'][q+4]-.001)
                    inner=mix(.602-first,inner,smooth(.602,.617,y))
                    throat_v=smooth(.63,.94,-z)
                    inner=mix(inner,.021*smooth(.621,.602,y)*face*bell(x,.39),throat_v)
                    width=w*(1.+(self.size-1)*smooth(.602,.631,y)+.046*bell(y-.654,.032))
                    depth=mix(f,.076,smooth(.608,.604,y)*throat_v)
                    # Draw the mastoid insertion in behind the ear. The back of
                    # the neck retains its full width lower down.
                    inset=.0053*smooth(.669,.723,y)*smooth(-.68,.06,z)
                    p=Vector((x*(width+r-inset),y-inner,z*((b if z>0 else depth)+r)))
                    shade=.927+.077*scm+.052*throat-.096*hollow+.048*collar
                    shade-=.118*smooth(.620,.685,y)*(.64+.36*face)
                    shade-=.084*bell(abs(x)-slope+.253,.18)*face
                    shade-=.082*bell(y-.624,.009)*bell(x,.23)*face
                    shade-=.043*bell(abs(x)-.89,.19)*bell(y-.633,.034)
                color=self.skin*shade
                color.x*=1.015
                # Contact shade under the maxilla moves with the neck UV.
                shadow=smooth(.606,.696,p.y)*smooth(.005,-.05,p.z)
                color*=.982-.108*shadow
                row.append(self.point(1,p,color,6,(j/56,(p.y-.58)/.15)))
            if previous:self.bridge(previous,row,1)
            previous=row

    def jersey(self):
        # Refine both directions of the shirt pattern. The side panels
        # end in two 40-edge armholes, stitched to matching sleeve contours.
        m,n=43,56
        self.grid={}
        base=self.offset[1]
        d=self.old
        for i in range(m):
            for j in range(n+1):
                col=j%n
                side=min(col,n-col,abs(col-28))
                if 26<i<38 and side<4:continue
                p=Vector()
                uv=Vector((0.,0.))
                for a in range(i//2,(i+1)//2+1):
                    for b in range(j//2,(j+1)//2+1):
                        idx=base+a*29+b
                        weight=(1.-abs(a-i/2))*(1.-abs(b-j/2))
                        p+=Vector(d['position'][idx*3:idx*3+3])*weight
                        uv+=Vector(d['uv'][idx*2:idx*2+2])*weight
                ang=j*(2*pi/n)
                y=p.y
                slack=1.-smooth(.018,.34,y)
                flank=smooth(.032,.163,abs(p.x))
                phase=self.phase
                # Asymmetric ridges and narrow compression valleys. Folds
                # fan out from each hip and fade before the printed number.
                sweep=y+.067*sin(ang+.44*sin(phase))+.026*sin(3*ang+phase)
                hem=y+.017*sin(ang*3+phase)+.009*sin(ang*5-.7)
                gathering=(.31+.69*flank)*smooth(-.016,.036,y)
                valley=bell(hem-.065,.011)+.79*bell(sweep-.157,.016)
                crown=bell(hem-.044,.018)+.84*bell(sweep-.131,.025)
                crease=(.0078*crown-.0057*valley)*gathering
                crease+=.0026*sin(9*ang+phase+11*y)*slack
                # Diagonal tension lines from the underarm terminate
                # beside the sternum, leaving the club crest undistorted.
                fold=bell(y-.351,.107)*cos(ang)**4
                pull=y-.67*abs(p.x)+.019*sin(3*ang+phase)
                gather=flank*bell(y-.338,.115)
                crease+=gather*(.0061*bell(pull-.212,.029)-.0048*bell(pull-.25,.018))
                crease+=.0036*fold*sin(47*y+5*sin(ang)+phase)
                # Gentle pectoral fall and the span between chest and belt.
                p.x*=1.014+.012*slack-.054*smooth(.4,.55,y)
                p.z*=1.005+.013*bell(y-.255,.085)
                p.x-=crease*cos(ang)
                p.z+=crease*sin(ang)
                chest=bell(abs(p.x)-.081,.066)*bell(y-.435,.064)*smooth(.0,-.098,p.z)
                pec_line=bell(y-.378-.093*abs(p.x),.019)*smooth(.0,-.098,p.z)
                scapula=bell(abs(p.x)-.098,.055)*bell(y-.469,.079)*smooth(.0,.09,p.z)
                p.z+=.006*scapula-.008*chest+.0026*pec_line
                # Fold the shirt under the V, keeping its painted chest
                # and sleeves continuous without filling the neckline.
                tuck=smooth(.527,.57,y)*smooth(.109,.048,abs(p.x))*smooth(.0,-.06,p.z)
                p.z+=.039*tuck
                p.y+=(.005+.006*sin(ang*3+phase))*(1.-smooth(.016,.123,y))
                shade=.935+.021*sin(ang*2)+.031*bell(y-.428,.09)+5.3*crease
                shade+=.041*chest+.032*scapula-.066*pec_line
                shade-=.164*valley*gathering+.119*gather*bell(pull-.25,.021)
                shade-=.204*fold+.175*bell(y+.008,.015)
                neckline=.526+.043*(1.-max(.0,1.-abs(p.x)/.108)**2)
                shade-=.243*bell(y-neckline,.013)*smooth(-.012,-.08,p.z)
                # Keep the tucked hem aligned with the shorts, even with
                # the chest and pelvis counter-rotating during a power hit.
                hip_weight=.955*(1.-smooth(.018,.212,y))
                if hip_weight:
                    p=p.lerp(self.inv[1] @ (self.rest[0] @ p),hip_weight)
                self.grid[i,j]=self.point(1,p,(shade,shade,shade),1,uv,(0,hip_weight))
                if j==n and (i,0) in self.grid:self.data['seams'].extend([self.grid[i,0],self.grid[i,n]])
        for i in range(m-1):
            for j in range(n):
                if 26<=i<38 and (j<4 or 24<=j<32 or j>=52):continue
                self.quad(self.grid[i,j],self.grid[i,j+1],self.grid[i+1,j],self.grid[i+1,j+1])

    def armhole(self,side):
        path=[(38,k) for k in range(4)]+[(i,4) for i in range(38,26,-1)]
        path+=[(26,k) for k in range(4,-4,-1)]+[(i,-4) for i in range(26,38)]
        path+=[(38,k) for k in range(-4,0)]
        # The old UV seam falls at the centre of the left armpit.
        ids=[self.grid[i,((28 if side==1 else 0)-k*side)%56] for i,k in path]
        for n,j in enumerate(ids):
            a=n*pi/20
            p=self.local[j]
            p.x=mix(p.x,side*(.169-.013*cos(a)),.57)
            p.z=mix(p.z,.101*sin(a),.61)
            p.y=mix(p.y,.487+.094*cos(a),.70)
            if side==-1 and n in (0,20):
                self.local[self.grid[path[n][0],56]]=p.copy()
        return ids

    def sleeve(self,k,side):
        rim=self.armhole(side)
        previous=[]
        straps=[]
        for row in range(16):
            ring=[]
            for n,j in enumerate(rim):
                a=n*pi/20
                ca,sa=cos(a),sin(a)
                edge=self.inv[k] @ (self.rest[1] @ self.local[j])
                # Sew a rounded deltoid into a relaxed raglan sleeve. The
                # underarm travels a much shorter distance than the shoulder.
                length=.178+.009*sa-.006*ca+.005*(self.number==12)
                radius=(.068+.004*sa*sa+.0014*sin(7*a+self.phase))*self.size
                if row<=10:
                    t=row/10
                    top=smooth(-.72,.81,ca)
                    middle=Vector((side*(ca*.070-.014),-.076+.114*top,.089*sa))
                    start=edge.lerp(middle,.75)
                    end=Vector((side*(ca*.065-.005),-length+.023,.075*sa))
                    arch=Vector((side*(ca*.084-.013),-.136+.115*top,.087*sa))
                    p=bez(edge,start,arch,end,t)
                    weight=1.-smooth(.0,.81-.13*top,t)
                    # Ease gathers along the inner arm, with a flatter
                    # stretched deltoid and a turned seam at the cuff.
                    bias=t+.15*sa+.059*sin(3*a+self.phase)
                    pleat=(bell(bias-.55,.108)-.96*bell(bias-.695,.08))*(1.-.82*top)
                    crease=(.68*sin(5*a+4*t+side)+1.21*pleat)*sin(t*pi)
                    p.x+=.0038*side*ca*crease
                    p.z+=.0045*sa*crease
                    tone=.865+.091*ca+.102*crease-.174*bell(ca+1,.56)
                    tone+=.051*bell(t-.43,.23)*top-.116*bell(t-.91,.079)
                    col=BLUE*tone
                    if row==0:col*=.88
                    if row==1:col=col.lerp(SEA,.15)
                    if n in (2,38) and 1<row<=10:col=col.lerp(SEA,.39)
                    tex=2
                else:
                    step=row-11
                    weight=0.
                    depth=[.019,.015,.012,.002,0][step]
                    thick=[1.004,1.012,1.013,1.01,.944][step]
                    p=Vector((side*ca*radius*thick-side*.004,-length+depth,sa*radius*thick))
                    col=[DARK,WHITE,DARK,DARK,NAVY][step]*(.938+.061*ca)
                    tex=0
                idx=self.point(k,p,col,tex,other=(1,weight))
                if row==0:self.data['seams'].extend((idx,j))
                ring.append(idx)
            if previous:self.bridge(previous,ring,side)
            previous=ring
            if row<=10:straps.append(ring)
        # Raised double piping travels with the shoulder blend on both
        # edges of the raglan. Follow the cuff instead of the world axes.
        for center in (-2,2):
            last=[]
            for row,ring in enumerate(straps):
                band=[]
                for d,c in [(-.38,DARK),(-.27,SEA),(.12,SEA),(.15,WHITE),(.38,WHITE),(.45,DARK)]:
                    a=ring[center]
                    b=ring[center+(-1 if d<0 else 1)]
                    p=self.local[a].lerp(self.local[b],abs(d))
                    p.x+=side*.0016
                    band.append(self.point(k,p,c*(.76+.24*sin(pi*row/11)),3,other=self.blends.get(a)))
                if last:
                    for j in range(5):self.quad(last[j],last[j+1],band[j],band[j+1],side)
                last=band
        # Fold the cuff inward over the upper arm; elbows are separate skin.
        ring=[]
        for j in previous:
            p=self.local[j]
            ring.append(self.point(k,(p.x*.59,p.y+.009,p.z*.59),NAVY*.63))
        self.bridge(previous,ring,side)

    def arm(self,k,side):
        lower=k+1
        wrist=k+2
        cover=self.old['color'][(self.offset[k]+5)*3]<.32
        tape=cover or self.offset[wrist]-self.offset[lower]>130
        wristlet=NAVY if cover else WHITE
        # In the rest pose the elbows and wrists are already bent. Use the
        # plane bisecting the adjoining segments, and continuous skin weights,
        # to carry the olecranon through an extension without a visible cap.
        elbow=self.rest[lower].translation
        eq=self.rest[k].to_quaternion().slerp(self.rest[lower].to_quaternion(),.5)
        angles=[atan2(HAND['points'][j][2],HAND['points'][j][0]) for j in HAND['wrist']]
        prev=[]
        # Distance from elbow, transverse/anteroposterior radius in mm.
        profiles=[(-209,51,56),(-178,55,57),(-154,55,58),(-144,56,58),
            (-128,54,56),(-109,51,55),(-83,48,51),(-60,44,46),
            (-44,42,44),(-28,41,42),(-14,41,42),(0,42,41),
            (14,41,40),(28,41,42),(41,43,44),(55,44,45),(75,43,44),
            (99,41,42),(124,38,40),(149,35,37),(176,32,35),
            (199,29,33),(222,27,32),(242,25,31),(252,24,30),
            (263,24,30)]
        for row,(mm,rx,rz) in enumerate(profiles):
            ring=[]
            axis=k if mm<0 else lower
            for a in angles:
                x,z=cos(a),sin(a)
                t=mm*.001
                bulge=bell(mm+122,65)*smooth(.06,-.84,z)
                tricep=bell(mm+81,63)*smooth(.03,.8,z)
                extensor=bell(mm-76,62)*smooth(-.2,.87,x)*smooth(.68,-.31,z)
                flexor=bell(mm-51,48)*smooth(.25,-.61,x)
                elbow_tip=bell(mm,19)*smooth(.37,.9,z)
                tendon=bell(mm+22,19)*smooth(.0,-.79,z)
                ridge=bell(mm-67,64)*bell(x-.83,.28)
                taper=1.+.065*tricep+.127*bulge+.10*extensor+.066*flexor+.109*elbow_tip
                taper+=.024*ridge-.039*tendon
                taper*=self.size*(1.014 if cover else 1.)
                dx=side*(x*rx*taper+2.3*bell(mm-78,60))*.001
                dz=(z*rz*taper+2.6*bell(mm+36,55)-2.2*bell(mm-104,56))*.001
                p=Vector((dx,-t-(.313 if mm<0 else 0),dz))
                link=None
                if abs(mm)<=60:
                    mid=elbow+eq @ Vector((dx,-t,dz))
                    p=p.lerp(self.inv[axis] @ mid,.93*bell(mm,37))
                    weight=.5*(1.-smooth(0.,60.,abs(mm)))
                    link=(lower if mm<0 else k,weight)
                if mm>235:
                    link=(wrist,.21*smooth(235.,270.,mm))
                shade=(.942+.049*x-.03*z+.054*extensor+.044*bulge+.048*ridge)
                shade-=.068*tendon+.07*bell(mm+124,19)
                shade-=.06*bell(z-.19,.25)*bell(mm+107,64)
                shade*=1.-.28*smooth(148.,186.,-mm)
                shade*=1.-.133*bell(mm-5,17)*smooth(.04,-.85,z)
                cloth=cover and mm<242
                if cloth:
                    shade+=.032*cos(mm*.28+sin(5*a))+.032*sin(a*8)
                    c=NAVY*shade
                else:
                    c=self.skin*shade
                    c.y*=1.-.05*elbow_tip
                    c.z*=1.-.062*elbow_tip
                    if tape:c*=1.-.184*bell(mm-247,16)
                ring.append(self.point(axis,p,c,other=link))
            if prev:self.bridge(prev,ring,side)
            prev=ring
        if tape:
            last=[]
            for y,r,col in [(203,0.90,NAVY),(205,1.,wristlet*.76),(207,1.025,wristlet),(215,1.025,wristlet),
                            (218,1.024,SEA if cover else BLUE),(221,1.024,SEA if cover else BLUE),
                            (224,1.024,wristlet),(242,1.02,wristlet),(245,1.,wristlet*.73),(246,.86,NAVY)]:
                ring=[]
                for a in angles:
                    x,z=cos(a),sin(a)
                    rr=r*(1.-.00215*(y-203))
                    ring.append(self.point(lower,(side*.032*x*rr,-.001*y,.037*z*rr),col*(.927+.073*x)))
                if last:self.bridge(last,ring,side)
                last=ring
        palm=[]
        for x,y,z,crease in HAND['points']:
            inner=smooth(.006,-.018,x)
            pads=smooth(-.108,-.166,y)
            skin=self.skin.lerp(Vector((.943,.722,.622)),.29*inner+.12*pads)
            skin.y*=1.-.041*pads
            skin.z*=1.-.045*pads
            skin*=.996-.19*crease+.024*smooth(.0,.014,x)
            weight=.36*smooth(-.013,.014,y)
            palm.append(self.point(wrist,(x*side,y,z),skin,other=(lower,weight)))
        self.bridge(prev,[palm[j] for j in HAND['wrist']],side)
        for tri in HAND['triangles']:
            self.data['index'].extend(palm[j] for j in (tri if side==1 else reversed(tri)))

    def build(self):
        from court_gear import footwear,protection,braid
        self.existing()
        for k,side in ((9,-1),(12,1)):
            footwear(self,k+2,side)
            protection(self,k+1,side)
            braid(self,k,side)
        self.neck()
        self.jersey()
        for k,side in ((3,-1),(6,1)):
            self.sleeve(k,side)
            self.arm(k,side)
        return self.data,self.local,self.blends
