extends RefCounted
## One stroke is planned in the hitter's coordinate system. The body's flight,
## the ball and the input are never modified here. The contact point selects
## a swing plane once. After that the arm follows an arc, even on a miss.
const POCKET:=Vector3(.25,2.15,-.402)
const OUTSIDE:=Vector3.RIGHT

var offset:=Vector3.ZERO
var strain:=0.
var description:=""
var take:="spike"
var backswing:="spike"
var approach_eta:=INF
var _rhythm:=.0
var _tempo:=1.
var _load_side:=.0
var _load_depth:=.0
var _side:=.0
var _chase:=.0
var _jam:=.0
var _low:=.0
var _lift:=.0
var _drive:=.0
var _slice:=.0
var _soft:=.0
var _roll:=.0
var _flat:=.0
var _plane:=Quaternion.IDENTITY
var _lean:=Vector3.ZERO
var _shoulder_lift:=.0
var _high_reach:=.0
var _approach:=Vector3.ZERO
var _sequence:=0

func gather(p)->void:
    _sequence+=1
    # Approach foot, take-off momentum and individual cadence affect the
    # backswing and recovery, never the collision radius or ball impulse.
    _rhythm=sin(p.gait+.87*p.shirt_id+2.39996*_sequence)
    _approach=(p.basis.inverse()*p.velocity).limit_length(6.)/6.
    backswing="round" if (_sequence+p.shirt_id)%3==2 or _approach.length()>.79 else "spike"
    _load_side=clampf(_approach.x*.5,-.46,.46)
    _load_depth=clampf(-_approach.z*.36,-.3,.36)

func read_set(local:Vector3)->void:
    # A single glimpse as the feet leave the ground. Only the wind-up uses it.
    _load_side=clampf((local.x-POCKET.x)/.43,-1.,1.)
    _load_depth=clampf((POCKET.z-local.z)/.42,-1.,1.)

static func effort(delta:Vector3)->float:
    var error:=delta/Vector3(.47,.34,.36 if delta.z<0. else .29)
    return smoothstep(.17,1.12,error.length())

func plan(model,local:Vector3,action:String,style:String,reach_factor:float=.0)->void:
    offset=local/model.scale-POCKET
    _side=clampf(offset.x/.37,-1.,1.)
    _chase=smoothstep(.012,.34,-offset.z)
    _jam=smoothstep(.022,.27,offset.z)
    _low=smoothstep(.032,.32,-offset.y)
    _lift=smoothstep(.02,.225,offset.y)
    _drive=float(style=="power")
    _slice=float(style=="cut")
    _soft=float(action=="tip")
    _roll=float(style=="roll")
    _flat=float(style=="drive")
    take="tip" if _soft else style if style in ["cut","power"] else "round" if _roll else "spike" if _flat else backswing
    _tempo=1.+.098*_drive-.045*_slice-.078*_soft-.09*_jam+.038*_chase+.032*_rhythm
    _tempo+=.063*_flat-.106*_roll
    strain=effort(offset)
    if _flat:description="抢点平打"
    elif _roll:description="收力轻打"
    elif _soft:description="探手轻吊"
    elif _jam>.23:description="收肘处理"
    elif _low>.48:description="低点击球"
    elif _chase>.24:description="前探扣球"
    elif _side>.36:description="侧身扣球"
    elif _side<-.36:description="转体扣球"
    elif _slice:description="切腕扣球"
    elif _drive:description="高点重扣"
    else:description="扣球"

    # Turn the chest around the pelvis. The shoulder moves with the jersey.
    _lean=Vector3(-.027-.16*_chase+.125*_jam-.069*_low,
        -.168*_side+.105*_chase-.105*_jam+.057*_slice,
        -.217*_side+.045*_lift)
    # Load the trunk and shoulder blade toward a reachable off-centre set.
    # The target stays fixed once the swing starts, including on a miss.
    var effort_weight:=reach_factor*smoothstep(.075,.27,offset.length())*(1.-smoothstep(.52,.84,offset.length()))
    _lean.x-=(.102*_chase+.063*_low)*effort_weight
    _lean.z+=(.087*_lift-.116*_side)*effort_weight
    _shoulder_lift=.034*effort_weight*_lift
    _high_reach=smoothstep(.12,.23,offset.y)*(1.-_soft) if reach_factor>.99 else .0
    # The high swing stays long through the wrist. Its contact path can
    # meet the ball during follow-through as well as on the palm's way up.
    if _high_reach>0.:
        strain=effort(offset-Vector3.UP*.145*_high_reach)
    var rot:=_rotation(_lean)
    var frame:Array=model.contact_frame(take)
    var pivot:Vector3=frame[0].origin
    var shoulder:Vector3=pivot+rot*(frame[6].origin-pivot)
    shoulder.y+=_shoulder_lift
    var fingertip:Vector3=frame[8]*Vector3(0,-.145,0)
    var axis:Vector3=rot*(fingertip-frame[6].origin)
    # Aim for the rear of the ball. Pick a limited rotation, not a point to
    # pull the wrist to. The rig's real bone lengths determine reach.
    var target:=POCKET+offset.limit_length(.55)+Vector3(0,-.008,.091)
    var desired:=(target-shoulder).normalized()
    var angle:=axis.angle_to(desired)
    _plane=Quaternion.IDENTITY
    if angle>.0001 and axis.cross(desired).length_squared()>.000000001:
        # When the set has already passed the shoulder, a late swing
        # follows through its natural arc instead of chasing the ball.
        var limit:=lerpf(.329,.094,smoothstep(.79,1.,strain))
        limit=lerpf(limit,.493,effort_weight)
        _plane=Quaternion(axis.cross(desired).normalized(),minf(angle,limit))

func sample_time(t:float)->float:
    # Keep the contact at zero while changing the acceleration and release.
    # A late, low set keeps the elbow folded behind the hand longer.
    var hold:=clampf(t+.008,.0,.058)*.87*_high_reach
    return (t-hold*(1.-smoothstep(.115,.31,t)))*(_tempo+.21*_low*(1.-smoothstep(-.034,0.,t)))

func windup_time(clock:float)->float:
    var lift:=minf(clock*(1.+.023*_rhythm),.263)
    return -.4+lift+.018*smoothstep(.265,.51,clock)

static func _rotation(angles:Vector3)->Basis:
    return Basis(Vector3.BACK,angles.z)*Basis(Vector3.RIGHT,angles.x)*Basis(Vector3.UP,angles.y)

static func _turn(j:Array,first:int,last:int,pivot:Vector3,rot:Basis)->void:
    for k in range(first,last+1):
        j[k]=Transform3D(rot*j[k].basis,pivot+rot*(j[k].origin-pivot))

func windup(j:Array,amount:float)->void:
    if amount<.0001:return
    var draw:=(.125*_rhythm-.10*_load_side+.057*_approach.x)*amount
    _turn(j,1,8,j[0].origin,_rotation(Vector3((.048-.063*_load_depth)*amount,draw,
        (-.082*_load_side+.043*_rhythm)*amount)))
    _turn(j,3,5,j[3].origin,_rotation(Vector3(-.108*_load_depth*amount,draw,.143*_load_side*amount)))
    _turn(j,6,8,j[6].origin,_rotation(Vector3(-.77*draw,-.106*_load_depth*amount,-1.23*draw)))
    _turn(j,12,14,j[12].origin,Basis(OUTSIDE,(.121*_rhythm-.12*_approach.z)*amount))

func stroke(j:Array,t:float,weight:float,air:float)->void:
    if weight<.0001:return
    var load:=1.-smoothstep(-.114,-.009,t)
    var snap:=smoothstep(-.106,-.012,t)*(1.-smoothstep(.024,.151,t))
    var release:=smoothstep(.002,.151,t)
    var hold:=1.-smoothstep(.08,.34,t)
    var extension:=smoothstep(-.144,-.024,t)*hold
    var finish:=release*weight
    var wind:=(_rhythm*.092+.138*_drive-.092*_jam)*load
    var twist:=.178*_slice+.132*_drive-.145*_soft-.172*_side+.082*_rhythm
    var body:=_lean*(.47*load+extension)
    body.x+=(.048*_flat+.139*_roll)*release
    body.y+=(.16*_flat-.24*_roll)*release
    body.x+=wind*.74+release*(-.12*_chase-.081*_drive+.089*_jam)
    body.y+=-wind+release*twist
    body.z+=.082*_rhythm*load+release*(.124*_side-.077*_slice)
    var chest:=_rotation(body*weight)
    _turn(j,1,8,j[0].origin,chest)
    if _shoulder_lift>0.:
        for k in range(6,9):j[k].origin.y+=_shoulder_lift*weight*snap
    # Keep the head steadier than the rib cage and the non-hitting hand
    # active as a counterweight throughout the pull-down.
    j[2].basis=_rotation(-body*weight*.61)*j[2].basis
    _turn(j,3,5,j[3].origin,_rotation(Vector3(
        -.26*_chase+.16*_jam+.13*_rhythm*load,
        -.26*_side-.14*_slice+.13*_drive,
        .36*_side-.22*_jam+.22*_rhythm*(.4+load))*weight))
    if air>.001:
        var scissor:=air*weight*(1.-smoothstep(.075,.238,t))*(.18*_side+.16*_chase+.095*_drive+.089*_rhythm)
        _turn(j,9,11,j[9].origin,_rotation(Vector3(-scissor,0,-.36*scissor)))
        _turn(j,12,14,j[12].origin,_rotation(Vector3(scissor,0,-.48*scissor)))

    # Swing the arm as a chain about its anatomical joints. Opening the
    # elbow on a high ball and folding on a tight ball need different arcs.
    var path:=Quaternion.IDENTITY.slerp(_plane,weight*extension)
    var sweep:=Vector3((.176*_drive-.118*_jam+.11*_rhythm)*load*weight+(.15*_jam-.14*_drive)*finish,
        (.34*_slice-.27*_side+.18*_rhythm+.13*_chase)*finish,
        (-.215*_side+.146*_slice+.107*_rhythm)*load*weight+(.248*_side-.142*_slice)*finish)
    sweep+=Vector3((.13*_roll-.145*_flat)*load*weight+(.29*_roll-.19*_flat)*finish,
        -.315*_roll*finish,(-.24*_roll+.17*_flat)*finish)
    _turn(j,6,8,j[6].origin,_rotation(sweep)*Basis(path))
    var bend:=(.254*_jam+.347*_low+.064*_soft)*snap+.093*_slice*load
    bend+=release*(.21*_jam+.185*_slice+.105*_drive+.09*_rhythm)
    if absf(bend)>.0001:
        var arm:Vector3=j[8].origin-j[6].origin
        var hinge:=arm.cross(Vector3(.81,.07,.72)).normalized()
        if hinge.length_squared()>.5:
            _turn(j,6,8,j[6].origin,Basis(hinge,bend*weight))
            _turn(j,7,8,j[7].origin,Basis(hinge,-2.*bend*weight))
    var whip:=smoothstep(-.038,.058,t)*(1.-smoothstep(.069,.174,t))
    var roll:=Vector3((.21*_jam-.17*_low)*snap+(-.235*_drive+.204*_soft)*whip,
        .57*_slice*extension+(.102*_side-.103*_rhythm)*release,
        .18*_side*snap+.27*_slice*whip)
    roll.x+=(.138*_flat-.38*_roll)*whip
    roll.y+=.23*_roll*whip
    j[8].basis=_rotation(roll*weight)*j[8].basis
