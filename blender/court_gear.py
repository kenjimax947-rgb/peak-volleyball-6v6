"""Court equipment, in millimetres in the existing ankle and leg frames."""
from math import sin, cos, pi, sqrt
from mathutils import Vector
from mesh_tools import smooth, bell, mix

def swatch(hexcode):
    return Vector(list(bytes.fromhex(hexcode)))/255

ink, slate, shadow, ice, chalk, pearl, cobalt, aqua, rubber = map(swatch,
    ('101b30','304467','182944','9fc7eb','f8fcff','c5d3e3','1158cb','28c9ef','252e44'))

def grid(kit,k,m,n,fn,flip=1,region=3):
    # Parametric patch. Coordinates stored for the knitted upper / gel shader.
    prev=[]
    for j in range(m+1):
        row=[]
        for i in range(n+1):
            p,c=fn(i/n,j/m)
            row.append(kit.point(k,Vector(p)*.001,c,region,(i/n,j/m)))
            if j and i:kit.quad(prev[i-1],prev[i],row[i-1],row[i],flip)
        prev=row

def footwear(kit,k,side):
    # Toe spring, forefoot, narrow arch and reinforced heel. Separate soles
    # stay inside the original 300 x 148 mm footprint and 98 mm ground depth.
    dark=kit.number in (3,12)
    upper=slate if dark else chalk
    primary=aqua if dark else cobalt
    trim=chalk if dark else aqua
    # z, half breadth, height at tongue, centre offset toward big toe
    last=[(-216,2,-48,13),(-211,27,-39,11),(-196,49,-32,7),
          (-176,61,-27,4),(-147,68,-18,1),(-125,69,-9,0),
          (-92,65,12,-2),(-59,58,32,-5),(-26,56,29,-4),
          (8,58,27,-2),(39,56,34,0),(64,46,33,0),(78,25,21,0),(82,2,10,0)]
    def section(z):
        for a,b in zip(last,last[1:]):
            if z<=b[0]+.001:
                t=(z-a[0])/(b[0]-a[0])
                return [mix(x,y,t) for x,y in zip(a[1:],b[1:])]
        return last[-1][1:]
    def base(z):
        return -98+15*smooth(-163,-216,z)+4*smooth(52,82,z)+6*bell(z+39,32)
    def seat(z):
        return -61+10*smooth(-160,-216,z)+6*smooth(-44,64,z)-4*bell(z+64,31)
    # Section around the foot from medial edge, through tongue, to lateral edge.
    def top(z,t,offset=0):
        w,h,center=section(z)
        a=t*pi*.5
        rise=cos(a)
        y=mix(seat(z),h,max(0,rise)**.83)
        x=(w*.952+offset)*sin(a)
        return (x-center*side,y+offset*rise,z)
    def vamp(u,v):
        t=2*u-1
        z=-216+298*v
        lace=smooth(-177,-129,z)*smooth(-35,-62,z)*smooth(.38,.235,abs(t))
        toe=smooth(-192,-202,z+22*t*t)
        lining=upper.lerp(ink,.42*lace+.12*toe)
        return top(z,t),lining*(1-.21*t*t-.11*bell(z+59,13))
    grid(kit,k,34,20,vamp,-1,4)
    # Bevelled midsole and carbon-rubber outsole following the same last.
    layers=[(.0,.91,rubber),(.045,.985,ink),(.18,1.,primary),(.235,1.01,primary),
            (.25,1.009,pearl),(.34,1.02,chalk),(.48,1.023,chalk),(.52,1.006,pearl),
            (.55,1.008,pearl),(.59,1.025,chalk),(.88,1.013,chalk),(.97,.985,pearl),(1,.952,shadow)]
    for s in (-1,1):
        def sole(u,v):
            z=-216+298*u
            w,h,c=section(z)
            t,r,col=layers[round(v*(len(layers)-1))]
            y=mix(base(z),seat(z),t)
            arch=bell(z+46,30)
            y+=5*arch*sin(t*pi)
            return (s*w*r-side*c,y,z),col.lerp(primary,arch*.68*(1-t))
        grid(kit,k,len(layers)-1,34,sole,-s)
        # Reinforced heel counter with a forked, rising forefoot support.
        for z1,z2,t1,t2,width,col in [(-31,74,.78,.46,.135,shadow),
                (-143,-44,.82,.345,.088,primary),(-105,-16,.86,.51,.076,trim),
                (-61,39,.345,.73,.095,primary),(-157,-57,.27,.30,.076,pearl if not dark else ink)]:
            def overlay(u,v):
                t=mix(t1,t2,u)+width*(v*2-1)*(.21+.79*sin(pi*u)**.51)
                return top(mix(z1,z2,u),s*t,1.65+1.1*sin(pi*v)),col*(.77+.23*sin(pi*v))
            grid(kit,k,4,12,overlay,s)
        for j in range(5):
            # Five pairs of bonded eyelets and alternating crisscross laces.
            z=-151+20*j
            def eye(u,v):
                a=2*pi*u
                return (
                    top(z+5*cos(a)*(.58+.42*v),s*(.255+.049*sin(a)*(.58+.42*v)),3.2),ink if v<.5 else primary)
            grid(kit,k,1,8,eye,s)
            def lace(u,v):
                t=s*.255*(1.-2*u)
                depth=z+17*u+5*(v-.5)
                return top(depth,t,3.4+(3 if s>0 else 1)*sin(pi*u)+.91*sin(pi*v)),(chalk if dark else shadow)*(.75+.25*sin(pi*v))
            grid(kit,k,2,8,lace,-s)
    # Outsole flex channels, segmented traction blocks and toe/heel caps.
    def bottom(u,v):
        z=-216+298*v
        w,h,c=section(z)
        return ((2*u-1)*w*.91-c*side,base(z),z),rubber
    grid(kit,k,34,1,bottom)
    for j in range(12):
        def tread(u,v):
            z=-199+j*22+17*v+5*abs(u-.5)
            w,h,c=section(z)
            return ((2*u-1)*w*.84-c*side,base(z)-.85,z),primary if j in (1,7,10) else slate
        grid(kit,k,1,4,tread)
    for z,s in [(-216,-1),(82,1)]:
        def cap(u,v):
            x,y,_=top(z,2*u-1)
            return (x,mix(base(z),y,v),z),primary if v<.32 else upper
        grid(kit,k,4,10,cap,s)
    # Cushioned ankle roll with a dark inner lip around the sock.
    def collar(u,v):
        a=2*pi*u
        r,h,col=[(.94,4,shadow),(1,16,primary),(1,24,primary),(.94,28,trim),
                 (.85,30,pearl),(.74,28,ink),(.68,5,ink)][round(v*6)]
        return (54*r*cos(a),h+9*sin(a)**2,6+65*r*sin(a)),col
    grid(kit,k,6,28,collar,-1)

def protection(kit,k,side):
    # A flexible cuff beneath a tri-lobed foam shell. Blend the upper band
    # into the thigh to avoid a gap at maximum knee flexion.
    # A rolled compression band sits on the thigh, above the moving shell.
    cuff=[(-454,58,61,ink),(-424,64,68,ink),(-392,67,73,shadow),
          (-378,69,75,ink),(-374,69,75,slate),(-369,69,75,slate),
          (-366,69,75,ink),(-355,70,76,shadow),(-352,70,76,slate),
          (-349,69,75,ink),(-347,57,62,ink)]
    prev=[]
    for y,rx,rz,col in cuff:
        row=[]
        for i in range(28):
            a=i*pi/14
            p=Vector((rx*sin(a),y+2*cos(2*a),-rz*cos(a)-3))
            row.append(kit.point(k-1,p*.001,col,5,(i/28,y*.01)))
        if prev:kit.bridge(prev,row,-1)
        prev=row
    rings=[(-99,48,53,ink),(-96,56,62,slate),(-91,57,64,shadow),
           (-87,57,64,ink),(-81,58,64,slate),(-74,59,65,shadow),
           (-47,61,65,ink),(-15,63,64,shadow),(16,63,64,ink),
           (39,61,63,slate),(52,56,57,ink),(59,42,42,ink)]
    last=[]
    for y,rx,rz,col in rings:
        row=[]
        for i in range(28):
            a=i*pi/14
            p=Vector((rx*sin(a),y,-rz*cos(a)))
            row.append(kit.point(k,p*.001,col*(.92+.08*cos(a)),5,(i/28,y*.01),(k-1,.82*smooth(4,60,y))))
        if last:kit.bridge(last,row,-1)
        last=row
    def pad(a,y,depth):
        return ((62+depth)*sin(a),y,-(66+depth)*cos(a))
    for left,right in [(-1.31,-.71),(-.69,.69),(.71,1.31)]:
        def foam(u,v):
            a=mix(left,right,u)
            curve=abs(2*u-1)**3
            y=-72+118*v+(1-2*v)*(14*curve+10*abs(a))
            rise=(sin(pi*u)*sin(pi*v))**.44
            seam=bell(y+44-13*abs(a),3.8)
            depth=2+(16 if left==-.69 else 10)*rise-3*seam
            return pad(a,y,depth),shadow.lerp(slate,rise*(.62-.39*seam))*(.85+.15*rise)
        grid(kit,k,14,10,foam,-1,5)
    for offset,col in [(-.19,ice),(.08,aqua)]:
        def mark(u,v):
            a=offset+.18*u+.09*v
            return pad(a,-28+9*v,19),col
        grid(kit,k,1,3,mark,-1)

def braid(kit,k,side):
    # Follow the actual folded shorts panel, including the hip blend.
    start=kit.offset[k]+120
    outer=0 if kit.old['position'][3*start]*side>0 else 8
    for row in range(1,6):
        strip=[]
        for r in (row,row+1):
            mid=kit.legacy[start+17*r+outer]
            for t,col in [(-.43,aqua),(-.36,aqua),(-.34,cobalt),(.18,cobalt),(.20,ice),(.26,ice)]:
                q=kit.legacy[start+17*r+(outer+(1 if t>0 else -1))%16]
                pt=kit.local[mid].lerp(kit.local[q],abs(t)*min(1.,(7-r)*.51))
                pt.x+=side*.0019
                strip.append(kit.point(k,pt,col,other=kit.blends.get(mid)))
        for i in range(5):kit.quad(strip[i],strip[i+1],strip[i+6],strip[i+7])

