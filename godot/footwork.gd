extends RefCounted
## Metres and radians. The ground motor owns translation. Here one phase
## corresponds to a complete left/right cycle, shared by the shoes and sound.
const Air=preload("res://air.gd")
const Avatar=preload("res://avatar.gd")
var travel:=Vector3.ZERO
var torso_turn:=.0
var foot_yaw:=.0
var gaze:=.0
var stop_weight:=.0
var rate:=2.
var load:=.0
var lean:=Vector3.ZERO
var portrait:=.0

# Lateral load, chest rotation, shoulder slope and step stagger.
# The feet stay planted during the slow transfer between supporting legs.
const STANCES={
    0:Vector4(-.042,.19,-.056,-.064),
    1:Vector4(.021,-.035,.015,.095),
    2:Vector4(.012,.042,.003,-.023),
    3:Vector4(.049,.182,.048,.077),
    4:Vector4(-.04,-.026,-.033,-.084),
    5:Vector4(.014,.19,-.017,.038),
    12:Vector4(-.028,.035,-.031,-.11)
}
const REST_GRIP={0:.42,1:.23,2:.32,3:.48,4:.9,5:.36,12:.23}

func reset()->void:
    travel=Vector3.ZERO
    torso_turn=.0
    foot_yaw=.0
    gaze=.0
    stop_weight=.0
    rate=2.
    load=.0
    lean=Vector3.ZERO
    portrait=.0

func advance(p,dt:float)->void:
    var local:Vector3=p.basis.inverse()*Air.horizontal(p.velocity)
    var speed:=local.length()
    var v:=local if not p.airborne else Vector3.ZERO
    var previous:=travel.length()
    var manual:bool=p.manual_footwork()
    travel=travel.move_toward(v,dt*(p.RUN_BRAKE if manual else 36.))
    var stride:=travel.length()
    var running:=smoothstep(.24,4.8,stride)
    var facing:=travel.normalized()
    var sideways:=absf(facing.x)
    var backward:=smoothstep(.12,.98,facing.z)
    # On a longer lateral chase, turn the hips into the run. On a short
    # adjustment step the feet stay open, with the chest facing the setter.
    var turn:float=-facing.x*running*(1.21-.51*backward)
    var turn_dt:=dt*1.7 if manual else dt
    foot_yaw=move_toward(foot_yaw,turn,turn_dt*8.9)
    torso_turn=move_toward(torso_turn,turn*.66,turn_dt*6.5)
    gaze=lerpf(gaze,p.head_pitch,1.-exp(-11.*dt))
    if not p.airborne and previous>speed+.12 and speed>1.:
        stop_weight=move_toward(stop_weight,1.,dt*8.2)
    else:stop_weight=move_toward(stop_weight,.0,dt*4.3)
    load=lerpf(load,stop_weight,1.-exp(-18.*dt))
    lean=lean.lerp(facing*running,1.-exp(-11.*turn_dt))
    var hz:=1.83+2.34*smoothstep(.0,7.5,stride)+.184*sideways
    rate=move_toward(rate,hz,dt*12.)
    p.gait_strength=move_toward(p.gait_strength,clampf(stride*.49,.0,1.),dt*8.5)
    if not p.airborne:
        p.gait+=dt*PI*rate*smoothstep(.095,.94,stride)

func _arms(p,j:Array,spine:Transform3D,hand:int,cycle:float,run:float,tempo:float,breath:float,relax:float,absorb:float)->void:
    var k:=3 if hand<0 else 6
    var side:=float(hand)
    var id:int=p.shirt_id
    var phase:=cycle*TAU
    var chest_width:float=.194+.005*sin(id*1.7)
    # The elbow trails the same-side leg at foot strike. Reverse the
    # opposition for a backpedal, retaining open arms during a shuffle.
    var stride:=run*clampf(-travel.dot(Basis(Vector3.UP,foot_yaw).z)/maxf(.92,travel.length()),-1.,1.)
    var swing:=cos(phase-.04)*stride
    var drag:=cos(phase-.41)*stride
    var asym:=side*sin(1.19*id+1.38)
    var drift:float=sin(p.body_clock*2.03+side+id)
    var shoulder:Vector3=spine*Vector3(side*chest_width,.516+.014*swing+.005*breath+.005*asym,-.01)
    var guard:=1.-relax
    var ready:=guard*(1.-run)
    var setter:=id in [1,7]
    # Setters keep their hands high. Receivers show the backs of loose
    # hands, with the lead hand just forward of the other, below the waist.
    var flare:=.177+.125*guard-.078*run+.027*drift+.123*absorb
    var a:float=-.04+ready*(.093*asym-.03)-.236*run+.031*drift-(.37+.415*tempo)*swing
    var b:float=.24+ready*((1.17 if setter else .71)-.161*asym)+1.09*run+.061*breath-(.41+.441*tempo)*drag
    a+=.36*absorb
    b+=.27*absorb
    var yaw:=Basis(Vector3.UP,torso_turn*.96)
    var upper:=yaw*Vector3(flare*side,-cos(a),-sin(a)).normalized()
    var cross_body:=.115+.238*ready+.142*run-.233*drag-.165*absorb
    var lower:=yaw*Vector3(-side*cross_body,-cos(b),-sin(b)).normalized()
    var elbow:=shoulder+.313*upper
    var wrist:=elbow+.287*lower
    # Blend the wrist target and elbow plane, then solve both segments
    # together. The palm settles against the hip without a one-frame snap.
    var blend:=relax
    var hip:=id==2 or (id==3 and hand>0)
    var palm:=Basis.IDENTITY
    if blend>0.:
        var reach:=Vector3(side*.235,-.073,-.098+.018*drift)
        var bend:=Vector3(side*.76,.07,.84)
        var roll:=side*.12
        var flex:=.26
        var inward:=-side*.10
        var pulse:=smoothstep(.38,.96,sin(p.body_clock*1.79+id))
        if hip:
            reach=Vector3(side*.189,.088+.009*breath,-.066)
            bend=Vector3(side*.94,.16,.68)
            roll=side*.42
            flex=.68
            inward=-side*.18
        elif id==0:
            # Hands loosely folded at the waistband, one in front of the other.
            reach=Vector3(.111,.086,-.202) if hand>0 else Vector3(-.071+.013*pulse,.086,-.249)
            bend=Vector3(side*.59,-.54,.54)
            inward=-side*(1.15 if hand>0 else 1.43)
            flex=.15
            roll=side*.78
        elif id==1:
            # A setter alternately opens the hands at waist height.
            reach=Vector3(side*.157,.028+.038*pulse+side*.021*breath,-.278)
            bend=Vector3(side*.48,-.41,.94)
            flex=1.26+.24*pulse
            roll=side*.49
            inward=-side*.39
        elif id==4 and hand>0:
            # Raise and flex the hitting hand just outside the number.
            reach=Vector3(.253,.264+.071*pulse,-.25)
            bend=Vector3(.49,-.95,.42)
            flex=2.15+.48*pulse
            roll=.87
            inward=-.25
        elif id==5:
            # Open the shoulders, holding the hands behind the back.
            reach=Vector3(side*.086,.063+.006*breath,.177+.027*side)
            bend=Vector3(side*.9,-.34,-.23)
            inward=-side*1.12
            flex=-.04
            roll=-side*.64
        elif id==12:
            reach=Vector3(side*.232,-.019+.017*breath,-.218+.067*side)
            bend=Vector3(side*.85,-.28,.87)
            flex=.74
            roll=side*.82
            inward=-side*.26
        var rest:=spine*reach
        var axis:=(wrist-shoulder).normalized()
        var pole:=(upper-axis*axis.dot(upper)).normalized()
        pole=pole.slerp((spine.basis*bend).normalized(),blend)
        wrist=wrist.lerp(rest,blend)
        p._chain(k,shoulder,wrist,pole,.313,.287)
        elbow=j[k+1].origin
        wrist=j[k+1]*Vector3(0,-.287,0)
        palm=spine.basis.orthonormalized()*Basis(Vector3.BACK,inward)*Basis(Vector3.RIGHT,flex)*Basis(Vector3.UP,roll)
    for i in 2:
        var y:=((shoulder-elbow) if i==0 else (elbow-wrist)).normalized()
        var z:=yaw.x.cross(y).normalized()
        j[k+i]=Transform3D(Basis(y.cross(z),y,z),shoulder if i==0 else elbow)
    var twist:=side*(-.16+.055*drift-.21*drag+(.39 if setter else .96)*ready)
    var pitch:=.038*breath+.071*drag-.105*ready-.09*absorb
    var hand_pose:Basis=j[k+1].basis*Basis(Vector3.UP,twist)*Basis(Vector3.RIGHT,pitch)
    if blend>0.:
        hand_pose=hand_pose.slerp(palm,blend)
    j[k+2]=Transform3D(hand_pose,wrist)

func pose(p,j:Array,dt:float,target:float)->void:
    portrait=move_toward(portrait,target,dt*3.7) if dt>0. else target
    var relax:=smoothstep(.0,1.,portrait)
    var motion:float=p.body_clock
    var phase:float=p.gait
    var run:float=p.gait_strength
    var speed:=travel.length()
    var direction:=travel.normalized()
    var tempo:=smoothstep(1.45,6.64,speed)
    var sway:float=sin(motion*1.42+p.shirt_id*1.108)
    var breath:float=sin(motion*2.59+p.shirt_id*1.73)
    var long_breath:float=sin(motion*.871+p.shirt_id*.732)
    var style:Vector4=STANCES.get(p.shirt_id,Vector4(.025,.108,.031,.054))
    var transfer:float=sin(motion*1.13+.84*p.shirt_id)
    var low:=relax if p.shirt_id==12 else .0
    var fall:float=1.-p.landing/.236
    # Absorb through the ankles, knees and hips, then let the spine return
    # a fraction later. The recovery starts and ends with zero velocity.
    var settle:float=(.151 if p.swung_this_jump else .109)*smoothstep(.0,.35,fall)*(1.-smoothstep(.34,1.,fall))
    var crouch:float=.101*smoothstep(.0,1.,1.-p.prep/p.JUMP_PREP) if p.prep>=0. else .0
    var absorb:=smoothstep(.035,.43,fall)*(1.-smoothstep(.43,1.,fall))
    var support:float=cos(phase-.96)
    var opposition:=clampf(-direction.dot(Basis(Vector3.UP,foot_yaw).z),-1.,1.)
    var bob:float=-cos(2.*phase-1.72)*(.012+.012*tempo)*run
    var shift:float=.023*long_breath*(1.-run)+.022*support*run+(style.x+.013*transfer)*relax
    var center:=Vector3(shift,.827+.006*breath+.105*relax+.021*run+bob,.078-.059*run-.049*relax+.065*absorb)
    center.y-=crouch+settle+.048*load+low*.049+relax*(.004+.005*transfer)
    var hips:=Basis(Vector3.UP,foot_yaw+.115*cos(phase)*run*opposition+.039*sway*(1.-run))
    hips*=Basis(Vector3.BACK,-.053*sin(phase+.12)*run+.022*long_breath)
    if relax>0.:
        hips*=Basis(Vector3.UP,-style.y*.49*relax)*Basis(Vector3.BACK,-.71*style.z*relax)
    j[0]=Transform3D(hips,center)
    var pitch:float=-.334+.296*relax+.018*breath+.095*run+.133*lean.z-.162*absorb-.112*load-.64*crouch
    pitch-=.141*low
    var twist:float=torso_turn-.195*run*cos(phase-.07)*opposition-.043*sway+(style.y+.019*transfer)*relax
    var tilt:float=-.121*lean.x+.053*sin(phase-.8)*run+.022*long_breath+(style.z+.014*transfer)*relax
    var rib:=Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,twist)
    var spine:=Transform3D(rib.scaled_local(Vector3(1.,Avatar.BUILD[p.shirt_id],1.)),center)
    j[1]=spine
    var head:=Basis(Vector3.UP,.038*sin(motion*1.24+p.uid)+.16*torso_turn+(-.099-.29*style.y+.054*transfer)*relax)
    head*=Basis(Vector3.RIGHT,lerpf(gaze,p.head_pitch,relax)+.013*breath-.23*settle)
    head*=Basis(Vector3.BACK,.24*tilt-.018*sway)
    j[2]=Transform3D(head,spine*Vector3(.0,.708,-.018))
    p.model.grip=.307+.044*breath+.311*run+.114*relax+.043*sin(1.44*p.shirt_id)-.09*absorb
    if relax>0.:
        var curl:float=REST_GRIP.get(p.shirt_id,.4)
        p.model.grip=lerpf(p.model.grip,curl+.083*breath,relax)
    for side in [-1,1]:
        var k:=9 if side<0 else 12
        var cycle:=fposmod(phase/TAU+(.5 if side<0 else .0),1.)
        # Constant velocity during the loaded part of each stride. During
        # recovery the heel folds up behind the hip before the knee comes through.
        var contact:=minf(.525,.776*rate/(2.*maxf(.5,speed)))
        var span:=minf(.388,speed*contact/rate)
        var flight:=clampf((cycle-contact)/(1.-contact),.0,1.)
        var airborne:=sin(PI*flight)
        var along:=span*(1.-2.*cycle/contact) if cycle<=contact else span*(smoothstep(.055,.928,flight)*2.-1.)
        var ahead:=direction*along
        # Project hip roll out of the sideways correction to keep a planted shoe level.
        var across:=Air.horizontal(hips.x).normalized()
        var lateral:=absf(direction.dot(across))
        # A shuffle never crosses the supporting knee. Opening the hips over
        # a long chase allows a full stride in the new direction.
        ahead-=across*ahead.dot(across)*lateral*.61
        var width:float=lerpf(.233-.077*relax+.037*absorb+.058*low,.118+.063*lateral,run)
        var home:=Vector3(width*side,.0,.0)
        home=Basis(Vector3.UP,foot_yaw)*home
        var lift:=airborne*(.084+.131*tempo)*run*(1.+.355*cos(PI*flight))
        var toe:=airborne*run*(-.55*cos(PI*flight)-.25)
        # The toe extends 217 mm in front of the ankle and the heel 83 mm
        # behind it. Roll on the edge of the sole until the foot clears it.
        var clearance:=.098*cos(toe)+maxf(.083*sin(toe),-.217*sin(toe))
        var sole:=home+ahead+Vector3(0,maxf(.098+lift,clearance),.042+side*.054*(1.-run))
        sole.z+=side*(style.w-.054)*relax
        var hip:Vector3=j[0]*Vector3(.102*side,0,0)
        # Shorten an overstride in the floor plane so the knee stays bent
        # instead of raising the supporting shoe off the floor.
        var reach:=sqrt(maxf(0.,.869*.869-(hip.y-sole.y)*(hip.y-sole.y)))
        var offset:=Vector2(sole.x-hip.x,sole.z-hip.z).limit_length(reach)
        sole.x=hip.x+offset.x
        sole.z=hip.z+offset.y
        var knee:=Basis(Vector3.UP,foot_yaw)*Vector3(.184*side,0,-1)
        p._chain(k,hip,sole,knee,.445,.426)
        var ankle:Vector3=j[k+1]*Vector3(.0,-.426,.0)
        var foot:=Basis(Vector3.UP,foot_yaw-.138*side)*Basis(Vector3.RIGHT,toe)
        j[k+2]=Transform3D(foot,ankle)
        _arms(p,j,spine,side,cycle,run,tempo,breath,relax,absorb)
