extends RefCounted
## Read-only estimate for the yellow marker. Sample only the right arm on a
## scratch pose. A miss here never advances a swing or launches the ball.
const Athlete=preload("res://athlete.gd")
const Air=preload("res://air.gd")
const Touch=preload("res://touch.gd")
const Timing=preload("res://strike_timing.gd")
const Ball=preload("res://volleyball.gd")
const STEP:=1./120.

static func _arm(p,plan,t:float,eta:float,yaw:float)->PackedVector3Array:
    var bones: Array[Transform3D]=[]
    bones.resize(15)
    var grip:=Athlete.Avatar.sample_into(bones,.0,plan.take,plan.sample_time(t))
    plan.stroke(bones,t,1.,1.)
    bones[7].origin=bones[6]*Vector3(0,-.313,0)
    bones[8].origin=bones[7]*Vector3(0,-.287,0)
    var after:float=eta+t
    var base:Vector3=p.position+p.velocity*after+Air.FLOOR*(.5*after*(after+STEP))
    var facing:=rotate_toward(p.rotation.y,yaw,4.9*maxf(.0,after))
    var world:=Transform3D(Basis(Vector3.UP,facing).scaled_local(p.model.scale),base)
    var points:=PackedVector3Array()
    points.resize(12)
    Athlete.sample_arm(points,bones,grip,world,1)
    return points

static func landing(p,source:Vector3,incoming:Vector3,eta:float,yaw:float,pitch:float,style:String,timing:String="")->Dictionary:
    var kind:="tip" if style=="tip" else "spike"
    var plan=p.attack
    if p.action not in ["tip","spike"]:
        # The setter is still feeding. Estimate the start of the swing
        # using current approach velocity and the chosen wrist angle.
        plan=Athlete.Stroke.new()
        plan.backswing=p.attack.backswing
        var body:Vector3=p.position+p.velocity*eta+Air.FLOOR*(.5*eta*eta)
        var facing:=rotate_toward(p.rotation.y,yaw,4.9*maxf(.0,eta-Athlete.SWING_START[kind]))
        var local:Vector3=Basis(Vector3.UP,-facing)*(source-body)
        plan.plan(p.model,local,kind,style,p.reach_factor())
    var probe:={"uid":p.uid,"attack":plan,"reach":plan.offset,"swing":.0,
        "human":p.human,"manual_timing":p.manual_timing}
    var before:=source-incoming*(4.*STEP)
    probe.prev=_arm(p,plan,-4.*STEP,eta,yaw)
    for i in range(-3,10 if timing==Timing.EARLY else 5):
        var time:=i*STEP
        var at:=source+incoming*time
        probe.joints_now=_arm(p,plan,time,eta,yaw)
        var hit:=Touch.probe(probe,before,at,STEP,kind)
        if hit:
            probe.swing=time
            var q:=Touch.quality(probe,hit)
            var forward:=Vector3(-sin(yaw),0.,-cos(yaw))
            var velocity:=incoming+Air.FLOOR*time
            var result:=Touch.shot(forward,pitch,style,velocity,p.velocity,hit,q,.0,absf(at.z),p.power_factor(),at.y)
            result=Timing.shape(result,timing)
            var spin:=Ball.spin_after(result[1],-hit.normal*Air.R,(result[0]-velocity)*Air.MASS)
            return Air.outgoing(at,result[0],spin)
        before=at
        probe.prev=probe.joints_now
    return {}
