extends RefCounted
## Dead-ball acting in model space. Call once after the motor has built the
## current pose and sampled its contact points. No world transform or contact
## data is modified. Reaction timing never advances independently of the game.
enum { PUMP, SALUTE, CLAP, NOD, FOLLOW, EXHALE }
const START:=.48
const LENGTH:=1.82
const UPPER:=.313
const FOREARM:=.287
var _rally:=Vector2i(-1,-1)
var _leader:=-1
var _delayed:={}
var _close:={}

func scorer()->int:return _leader

func _scorer(g)->int:
    # Include an attacker whose shot went off the opposing block. Ignore
    # the previous rally even when the point was an unreturned service error.
    var log_size:int=g.strike_log.size()
    for i in range(log_size-1,maxi(0,log_size-g.touch_total)-1,-1):
        var uid:int=g.strike_log[i].id
        if uid>=0 and g.athletes[uid].team==g.winner:return uid
    return -1

func apply(g)->void:
    if g.phase!="dead" or g.mode!="match" or g.winner<0 or g.replaying or g.paused_play or g.learning or g.online_active:return
    var clock:float=g.phase_time
    if clock<=START or clock>=LENGTH:return
    var point:int=g.score[0]+g.score[1]
    var key:=Vector2i(g.game_serial,point)
    if key!=_rally:
        _rally=key
        _leader=_scorer(g)
        _delayed.clear()
        _close.clear()
    for p in g.athletes:
        if not p.visible or (p.uid==g.active and not g.third_person and not g.preferences.cutaway()):continue
        if p.airborne or p.landing>.0 or p.prep>=.0 or p.action!="" or p.gait_strength>.08:
            _delayed[p.uid]=clock
            continue
        var won:bool=p.team==g.winner
        var lead:bool=p.uid==_leader
        var phase:int=(point*5+p.uid)%6
        var style:int=[CLAP,PUMP,NOD,CLAP,SALUTE,NOD][phase] if won else (FOLLOW if phase%2==0 else EXHALE)
        var late:float=_delayed.get(p.uid,START)
        if lead:style=SALUTE if point%3==0 else PUMP
        if late>.98 and won:style=NOD
        var seed:int=posmod(p.member_id*7+point*11,17)
        var start:=maxf(late,START+(.0 if lead else .025+.009*seed))
        var t:=clock-start
        if t<=.0:continue
        var settle:=smoothstep(.0,.29,t)*(1.-smoothstep(1.53,LENGTH,clock))
        if settle<.0001:continue
        # Keep a net-front player's hands clear of the tape. Avoid sweeping
        # through a neighbouring torso when two blockers land side by side.
        if not _close.has(p.uid):
            var tight:bool=absf(p.position.z)<.72
            for q in g.athletes:
                if q!=p and q.team==p.team and p.position.distance_squared_to(q.position)<.74*.74:
                    tight=true
                    break
            _close[p.uid]=tight
        var narrow:bool=_close[p.uid]
        if narrow and style in [PUMP,SALUTE,CLAP]:style=PUMP if lead else NOD
        var target:Vector3=g.last_floor if g.last_floor.is_finite() else g.ball.position
        if won:target=g.athletes[_leader].position if _leader>=0 and not lead else Vector3(0.,.0,p.side*3.1)
        var local:Vector3=p.to_local(target)
        var yaw:=clampf(atan2(-local.x,maxf(.35,-local.z)),-.65,.65)
        _act(p,style,settle,t*(.955+.006*seed),yaw,narrow,lead)

func _act(p,style:int,w:float,t:float,yaw:float,narrow:bool,lead:bool)->void:
    var j:Array=p.model.joints
    var won:=style<=NOD
    var side:=1. if (p.member_id+_rally.y)%3!=0 else -1.
    var beat:=smoothstep(.18,.37,t)*(1.-smoothstep(.37,.62,t))
    var nod:=smoothstep(.14,.37,t)*(1.-smoothstep(.37,.56,t))
    if style==NOD:nod+=.5*smoothstep(.5,.66,t)*(1.-smoothstep(.66,.86,t))
    var posture:=.081 if won else .054
    var pitch:=.261 if won else .11
    var tilt:=.0
    var head:=.05-.17*nod if won else -.23
    var twist:=yaw*.37
    if style==SALUTE:
        pitch+=.068*beat
        tilt=.049*side*beat
        head=.07+.146*beat
    elif style==PUMP:
        pitch+=.085*beat-.054*smoothstep(.41,.56,t)
        twist+=side*(.136*beat-.096*smoothstep(.36,.58,t))
        posture+=.012*beat-.017*smoothstep(.36,.56,t)
        head=.18*beat-.115*smoothstep(.39,.56,t)
    elif style==EXHALE:
        head-=.193*smoothstep(.04,.46,t)*(1.-smoothstep(.52,.94,t))
        pitch-=.101*beat
        yaw+=.102*sin(t*13.)*smoothstep(.09,.32,t)*(1.-smoothstep(.65,.88,t))
    elif style==FOLLOW:
        head+=.207*smoothstep(.45,.87,t)
    if narrow:twist=clampf(twist,-.076,.076)
    var old:Transform3D=j[1]
    var turn:=Basis(Vector3.UP,twist*w)*Basis(Vector3.RIGHT,pitch*w)*Basis(Vector3.BACK,tilt*w)
    var chest:=Transform3D(turn*old.basis,old.origin+Vector3.UP*(posture*w))
    var shoulder_map:=chest*old.affine_inverse()
    # Raise out of the receiving crouch while pinning both shoe transforms.
    j[0].origin=chest.origin
    j[1]=chest
    for i in [9,12]:
        var hip:Vector3=j[i].origin+chest.origin-old.origin
        var foot:Vector3=j[i+2].origin
        var pole:Vector3=(j[i+1].origin-j[i].origin).normalized()
        p._chain(i,hip,foot,pole,.445,.426)
    j[2].origin=shoulder_map*j[2].origin
    j[2].basis=j[2].basis.orthonormalized().slerp(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,head),w)
    var grip:=.27 if not won else .48
    if style==CLAP:grip=.0
    if style in [SALUTE,PUMP]:grip=1.42
    p.model.grip=lerpf(p.model.grip,grip,w)
    var frame:=Basis(Vector3.UP,twist)
    for k in [3,6]:
        var sign_arm:=1. if k==6 else -1.
        var arm_style:=style
        if style==SALUTE and not lead and sign_arm!=side:arm_style=NOD
        if style==PUMP and sign_arm!=side:arm_style=NOD
        var shoulder:Vector3=shoulder_map*j[k].origin
        _arm(j,k,sign_arm,shoulder,frame,arm_style,t,w,narrow)
    p.model.sync_mesh(p.body_clock,p.gait_strength)
    # The actor's ordinary facial pass runs before this overlay every tick.
    # Do not leave a separate timer, tween or callback behind on the model.
    if p.model.fp or not p.model.visible or not is_instance_valid(p.model.player_mesh):return
    var face:Vector3=p.model.uniform.get_shader_parameter("expression")
    var exhale:=smoothstep(.073,.264,t)*(1.-smoothstep(.416,.79,t))
    var emotion:=Vector3(.0,.32,.33*exhale)
    if lead:
        var grin:=smoothstep(.094,.55,t)
        emotion=Vector3(.24+.56*grin,.11+.23*exhale,.056+.81*exhale)
    elif won:
        emotion=Vector3(.49,.095,.051+.246*exhale)
    p.model.uniform.set_shader_parameter("expression",face.lerp(emotion,w))

# A standing presentation starts from the athlete's own idle pose. Keep the
# pelvis fixed and let the chest and shoulders lead the hand movement.
func welcome(p,style:int,t:float,strength:float)->void:
    var j:Array=p.model.joints
    var side:float=-1. if p.number() in [18,3,16,17,14] else 1.
    var beat:=smoothstep(.22,.575,t)*(1.-smoothstep(.59,.91,t))
    # The forearm can cross a half turn relative to the original idle pose.
    # Hold the fully posed arm across that arc. Blending two possible short
    # arcs there can teleport a wrist. Scale torso movement independently.
    var w:=smoothstep(.017,.35 if style==CLAP else .486,t)*(1.-smoothstep(1.14,1.57,t))
    var wind:float=side*(.096*beat-.076*smoothstep(.57,.92,t))
    var angle:float=(.066*beat-.053*smoothstep(.59,.92,t)) if style==PUMP else -.019
    var spine:Transform3D=j[1]
    var turn:=Basis(Vector3.UP,w*wind*strength)*Basis(Vector3.RIGHT,angle*w*strength)
    j[1].basis=turn*spine.basis
    var rotate:=Transform3D(turn,spine.origin-turn*spine.origin)
    j[2].origin=rotate*j[2].origin
    var nod:=.112*beat-.089*smoothstep(.53,.83,t) if style==PUMP else -.105*beat
    var face:=Basis(Vector3.UP,-.72*p.rotation.y)*Basis(Vector3.RIGHT,nod*strength)
    j[2].basis=j[2].basis.orthonormalized().slerp(face,w)
    var curl:=.02 if style==CLAP else 1.47
    p.model.grip=lerpf(p.model.grip,curl,w)
    var mid:Vector3=rotate*((j[3].origin+j[6].origin)*.5)
    for k in [3,6]:
        var s:=1. if k==6 else -1.
        var shoulder:Vector3=rotate*j[k].origin
        var variant:=NOD if style==PUMP and side!=s else style
        _arm(j,k,s,shoulder,Basis(Vector3.UP,wind),variant,t*.758,w,false,mid)

func _arm(j:Array,k:int,s:float,shoulder:Vector3,frame:Basis,style:int,t:float,w:float,narrow:bool,mid:Vector3=Vector3.INF)->void:
    var upper:=.06
    var flare:=.203
    var lower:=.37
    var inward:=.062
    var twist:=.28
    if style==PUMP:
        # Shoulder initiates. The fist peaks later, then the elbow is
        # snapped down towards the ribs and the forearm follows through.
        var haul:=smoothstep(.316,.539,t)
        var fist:=smoothstep(.392,.58,t)
        var settle:=smoothstep(.642,.933,t)
        upper=1.04-1.38*haul+.38*settle
        flare=.46-.15*haul
        lower=2.81-.97*fist-.91*settle
        inward=.23-.15*fist
        twist=-.86
    elif style==SALUTE:
        var up:=smoothstep(.12,.391,t)
        var relax:=smoothstep(.64,1.01,t)
        upper=.986+1.57*up-1.94*relax
        flare=.57+.081*up-.23*relax
        lower=2.55+.54*up-1.51*relax
        inward=.116-.35*up+.34*relax
        twist=-1.05
    elif style==NOD:
        upper=-.118
        lower=.83+.219*sin(8.7*t)
        inward=.089
    elif style==EXHALE:
        upper=-.118
        lower=.292
        inward=.105
    if narrow:
        upper=-.24
        lower=.39 if style==NOD else .188
        flare=.166
        if style==PUMP:
            # At the tape lead with a bent elbow instead of swinging out.
            var pull:=smoothstep(.332,.524,t)
            upper=-.27-.19*pull
            lower=2.87-1.04*pull
            flare=.34-.11*pull
            inward=.095
    var a:=frame*Basis(Vector3.RIGHT,upper)*Basis(Vector3.BACK,s*flare)
    var b:=frame*Basis(Vector3.RIGHT,lower)*Basis(Vector3.BACK,-s*inward)
    var hand:=b*Basis(Vector3.UP,s*twist)
    if style==CLAP:
        # The palm planes meet twice. Elbows bend out as hands move in.
        var close:=smoothstep(.185,.278,t)*(1.-smoothstep(.307,.432,t))
        close+=smoothstep(.435,.527,t)*(1.-smoothstep(.559,.698,t))
        var fan:=1.-close
        var span:=.026+.139*fan
        var wrist:=frame*Vector3(s*(span-.195),.015+.041*s+.022*fan,-.36)
        if mid.is_finite():
            # Reference both wrists to the actual shoulders of this player,
            # including the asymmetric idle pose and torso twist.
            wrist=mid+frame*Vector3(s*(.020+.139*fan),.015+.032*s+.022*fan,-.36)-shoulder
        var reach:=wrist.length()
        var axis:=wrist/reach
        var pole:=(frame*Vector3(s*.76,-.96,.31)).slide(axis).normalized()
        var along:=(UPPER*UPPER-FOREARM*FOREARM+reach*reach)/(2.*reach)
        var joint:=axis*along+pole*sqrt(maxf(.0,UPPER*UPPER-along*along))
        a=_aim(frame.x,joint)
        b=_aim(frame.x,wrist-joint)
        hand=frame*Basis(Vector3.RIGHT,2.32+.08*s)*Basis(Vector3.BACK,s*.19*fan)
    j[k]=Transform3D(j[k].basis.orthonormalized().slerp(a,w),shoulder)
    j[k+1]=Transform3D(j[k+1].basis.orthonormalized().slerp(b,w),j[k]*(Vector3.DOWN*UPPER))
    j[k+2]=Transform3D(j[k+2].basis.orthonormalized().slerp(hand,w),j[k+1]*(Vector3.DOWN*FOREARM))

func _aim(across:Vector3,direction:Vector3)->Basis:
    var y:=-direction.normalized()
    var z:=across.cross(y).normalized()
    return Basis(y.cross(z),y,z)

