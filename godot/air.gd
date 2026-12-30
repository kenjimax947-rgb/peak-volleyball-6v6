extends RefCounted
## SI units. Predictions never write to the live RigidBody. The drag and
## Magnus terms used here are the same functions applied in _integrate_forces.
const R:=.105
const MASS:=.270
const BASE_SPEED:=33.
const MAX_SPEED:=96.
const MAX_SPIN:=62.
const GRAVITY:=9.81
const SPIN_LOSS:=.17
const AREA_DRAG:=.0145
const LIFT:=.0082
const FLOOR:=Vector3.DOWN*GRAVITY

static func aerodynamic(v:Vector3,w:Vector3,phase:float)->Vector3:
    var speed:=v.length()
    var force:Vector3=-AREA_DRAG*speed*v+LIFT*w.cross(v)
    if w.length_squared()<19.0 and speed>6.0:
        # The wake of a nearly non-spinning serve changes sides as its seam
        # advances. It is a lateral force, never a displacement of the ball.
        var wobble:=sin(phase*10.7)+.57*sin(phase*18.1+1.2)
        force+=v.cross(Vector3.UP)*(.102*wobble)
    return force

static func path(pos:Vector3,velocity:Vector3,omega:Vector3,cutoff:float=R,phase:float=0.,step:float=.025,max_t:float=3.8)->Dictionary:
    var t:=0.
    var p:=pos
    var v:=velocity
    var w:=omega
    var net:=Vector3(0,99,0)
    var clearance:=.0
    var crossed:=false
    while t<max_t:
        var a:=FLOOR+aerodynamic(v,w,phase+t)
        var next:=p+v*step+a*(.5*step*(step+1./120.))
        if p.z*next.z<=0. and not crossed and absf(next.z-p.z)>.00001:
            crossed=true
            net=p.lerp(next,p.z/(p.z-next.z))
            # Clearance of the full sphere on a sloping path past the
            # cord and tape, including a 12 mm prediction tolerance.
            var slope:=absf((next.y-p.y)/(next.z-p.z))
            clearance=net.y-2.43-R*sqrt(1.+slope*slope)-.018*slope-.012
        if next.y<=cutoff and next.y<p.y:
            var portion:=clampf((p.y-cutoff)/(p.y-next.y),0.,1.)
            p=p.lerp(next,portion)
            t+=portion*step
            v+=a*(step*portion)
            break
        p=next
        v+=a*step
        w*=maxf(0.,1.-SPIN_LOSS*step)
        t+=step
    return {"p":p,"t":t,"v":v,"net":net,"cross":crossed,"clearance":clearance}

static func outgoing(pos:Vector3,velocity:Vector3,omega:Vector3)->Dictionary:
    # The first integration after the impulse advances with gravity alone.
    # Subsequent steps see the spin and drag applied by _integrate_forces.
    var dt:=1./120.
    var v:=velocity+FLOOR*dt
    var route:=path(pos+v*dt,v,omega,R,.0,dt)
    route.t+=dt
    route.launch=pos
    route.velocity=velocity
    route.spin=omega
    return route

static func position_after(p:Vector3,v:Vector3,w:Vector3,duration:float,phase:float=0.)->Vector3:
    var n:=maxi(1,ceili(duration*38.))
    var dt:=duration/n
    for i in n:
        var a:=FLOOR+aerodynamic(v,w,phase+i*dt)
        p+=v*dt+a*(.5*dt*(dt+1./120.))
        v+=a*dt
        w*=1.-SPIN_LOSS*dt
    return p

static func pass_speed(start:Vector3,goal:Vector3,duration:float,w:Vector3)->Vector3:
    # A setter's estimate at the instant of contact. After release the target
    # can move independently. This routine is never used for a human spike.
    var t:=maxf(.22,duration)
    var v:Vector3=(goal-start)/t-FLOOR*(.5*t)
    for i in 2:
        var miss:=goal-position_after(start,v,w,t)
        v+=miss/t
    return v

## A faster serve needs more topspin to keep the same flight corridor.
## A float must keep its low spin, so its usable pace gain can be smaller.
## Solve only before contact and do not rescue an aim into the net.
static func faster_serve(start:Vector3,v:Vector3,w:Vector3,pace:float)->Array:
    if pace<=1.:return [v,w]
    var route:=path(start,v,w)
    if not route.cross or route.clearance<=.0:return [v,w]
    var low:=1.
    var high:=pace
    var best:=[v,w]
    var forward:=horizontal(v)
    var right:=forward.cross(Vector3.UP).normalized()
    # Keep the best feasible pace. Dropping the gain by a fixed percentage
    # used to make a one-point upgrade noticeably slow a marginal serve.
    for step in 12:
        var factor:=high if step==0 else (high+low)*.5
        var accel:=factor-1.
        var spin:=w
        if w.length_squared()>=19.:
            var gravity_spin:=GRAVITY/(LIFT*maxf(1.,forward.length()))
            var roll:=(factor*factor-1.)*gravity_spin/factor-w.dot(right)*accel
            spin=(w-right*roll).limit_length(MAX_SPIN-1.)
        var result:=pass_speed(start,route.p,route.t/factor,spin).limit_length(v.length()*factor)
        if path(start,result,spin).clearance>=minf(.105,route.clearance*.84):
            if result.length_squared()>best[0].length_squared():best=[result,spin]
            if step==0:break
            low=factor
        else:high=factor
    return best

static func horizontal(v:Vector3)->Vector3:
    return Vector3(v.x,0,v.z)

static func in_bounds(p:Vector3)->bool:
    return absf(p.x)<=4.5001 and absf(p.z)<=9.0001
