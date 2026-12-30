extends SceneTree
## Verify the baked motion library without opening a window, driving a rally
## or applying the runtime reach solver. Positions in metres, -Z faces the net.
const Avatar=preload("res://avatar.gd")
const CLIPS=["spike","round","power","cut","tip"]
const CONTACT=26
const FPS=30.
var failures:=0
var model:=Avatar.new()

func _initialize()->void:
    call_deferred("run")

func require(ok:bool,message:String)->void:
    if not ok:
        print("FAIL ",message)
        failures+=1

func joint_angle(frame:Array,center:int)->float:
    var p:Vector3=frame[center].origin
    var a:Vector3=frame[center-1].origin-p
    var b:Vector3=frame[center+1].origin-p
    return rad_to_deg(a.angle_to(b))

func bend(frame:Array)->float:
    return .5*(joint_angle(frame,10)+joint_angle(frame,13))

func inspect(clip:String,frames:Array)->void:
    var upper:=Vector2(INF,0.)
    var lower:=Vector2(INF,0.)
    var backswing:=-INF
    var lead:=-INF
    var cock:=180.
    var pulled:=-INF
    var extension:=0.
    var carried:=0.
    var landing:=180.
    var max_step:=0.
    var max_rot:=0.
    var wrist_angle:=0.
    var elbow_angle:=0.
    var worst_frame:=-1
    var worst_joint:=-1
    var rot_frame:=-1
    var rot_joint:=-1
    var strike:Array=frames[CONTACT]
    var at_height:float=strike[8].origin.y-strike[6].origin.y
    for i in frames.size():
        var f:Array=frames[i]
        var tick:=i-CONTACT
        if tick>=-14 and tick<=8:
            for j in [3,6]:
                var u:float=f[j].origin.distance_to(f[j+1].origin)
                var l:float=f[j+1].origin.distance_to(f[j+2].origin)
                upper=Vector2(minf(upper.x,u),maxf(upper.y,u))
                lower=Vector2(minf(lower.x,l),maxf(lower.y,l))
        if tick>=-23 and tick<=-9:
            backswing=maxf(backswing,minf(f[5].origin.z-f[3].origin.z,f[8].origin.z-f[6].origin.z))
        if tick>=-11 and tick<=-2:
            lead=maxf(lead,f[5].origin.y-f[3].origin.y)
            if f[7].origin.y>=f[6].origin.y-.135:
                var rear:float=maxf(f[7].origin.z,f[8].origin.z)-f[6].origin.z
                if rear>.035:
                    pulled=maxf(pulled,rear)
                    cock=minf(cock,joint_angle(f,7))
        if tick in [-2,-1,0]:extension=maxf(extension,joint_angle(f,7))
        if tick>=3 and tick<=11:
            carried=maxf(carried,at_height-(f[8].origin.y-f[6].origin.y))
        if tick>=10 and tick<=22:landing=minf(landing,bend(f))
        # Check the rotation between adjacent bones, even when each
        # individual world-space track looks smooth through the release.
        if tick>=0 and tick<=12:
            var upper_q:Quaternion=f[6].basis.orthonormalized().get_rotation_quaternion()
            var fore_q:Quaternion=f[7].basis.orthonormalized().get_rotation_quaternion()
            var palm_q:Quaternion=f[8].basis.orthonormalized().get_rotation_quaternion()
            wrist_angle=maxf(wrist_angle,rad_to_deg(fore_q.angle_to(palm_q)))
            elbow_angle=maxf(elbow_angle,rad_to_deg(upper_q.angle_to(fore_q)))
        if tick>=-15 and tick<=-3:
            var prev:Array=frames[i-1]
            for j in [3,4,5,6,7,8]:
                var step:float=f[j].origin.distance_to(prev[j].origin)
                if step>max_step:
                    max_step=step
                    worst_frame=tick
                    worst_joint=j
                var rotation:Quaternion=f[j].basis.orthonormalized().get_rotation_quaternion()
                var old:Quaternion=prev[j].basis.orthonormalized().get_rotation_quaternion()
                var degrees:=rad_to_deg(rotation.angle_to(old))
                if degrees>max_rot:
                    max_rot=degrees
                    rot_frame=tick
                    rot_joint=j
    print("%s  upper %.3f..%.3f m, forearm %.3f..%.3f m, backswing %.3f m, lead %.3f m, draw %.3f m"%[clip,upper.x,upper.y,lower.x,lower.y,backswing,lead,pulled])
    print("   elbow cock %.1f deg, last two frames %.1f / %.1f deg, contact %.1f deg, wrist height %.3f m, drop %.3f m, landing knees %.1f deg"%[cock,joint_angle(frames[24],7),joint_angle(frames[25],7),joint_angle(strike,7),at_height,carried,landing])
    print("   largest windup step %.3f m at %+d frames joint %d, largest rotation %.1f deg/frame at %+d frames joint %d"%[max_step,worst_frame,worst_joint,max_rot,rot_frame,rot_joint])
    require(upper.x>.255 and upper.y<.355 and upper.y-upper.x<.055,clip+" upper-arm length")
    require(lower.x>.235 and lower.y<.335 and lower.y-lower.x<.055,clip+" forearm length")
    require(backswing>.10,clip+" both hands sweep behind the shoulders before launch")
    require(lead>.16,clip+" left hand leads overhead")
    require(pulled>.065 and cock<136.,clip+" loaded throwing arm")
    require(extension>143. and extension-cock>20. and at_height>.305,clip+" high reach and elbow extension near contact")
    require(carried>.24,clip+" follow through and recovery")
    require(landing<148. and bend(frames[-1])>landing+5.,clip+" knee bend then recovery after landing")
    print("   release wrist %.1f deg, elbow %.1f deg"%[wrist_angle,elbow_angle])
    require(wrist_angle<85. and elbow_angle<100.,clip+" excessive twist during follow-through")
    require(max_step<.39 and max_rot<125.,clip+" discontinuous windup")

func compare(a:String,b:String,frames:Dictionary)->void:
    var peak:=0.
    var at_contact:=0.
    var palm_turn:=0.
    for i in range(CONTACT-9,CONTACT+11):
        var f:Array=frames[a][i]
        var other:Array=frames[b][i]
        var delta:float=f[8].origin.distance_to(other[8].origin)
        if i==CONTACT:at_contact=delta
        peak=maxf(peak,delta)
        var q:Quaternion=f[8].basis.orthonormalized().get_rotation_quaternion()
        var r:Quaternion=other[8].basis.orthonormalized().get_rotation_quaternion()
        palm_turn=maxf(palm_turn,rad_to_deg(q.angle_to(r)))
    print("%s / %s  peak wrist separation %.3f m, at contact %.3f m, max palm angle %.1f deg"%[a,b,peak,at_contact,palm_turn])
    require(peak>.018 or palm_turn>6.,a+" and "+b+" need distinct strokes")

func run()->void:
    model.build(3,false)
    var frames:={}
    for clip in CLIPS:
        if not Avatar.animation.has(clip):
            require(false,"missing motion clip "+clip)
            continue
        var count:int=Avatar.animation[clip].size()
        if count<CONTACT+23:
            require(false,clip+" truncated, "+str(count)+" frames")
            continue
        var poses:=[]
        var valid:=true
        for i in count:
            model.sample(clip,(i-CONTACT)/FPS)
            for joint in model.joints:
                if not joint.is_finite() or absf(joint.basis.determinant())<.00001:valid=false
            poses.append(model.joints.duplicate())
        require(valid,clip+" finite transforms")
        if not valid:continue
        frames[clip]=poses
        inspect(clip,poses)
    var names:=frames.keys()
    for i in names.size():
        for j in range(i+1,names.size()):compare(names[i],names[j],frames)
    model.free()
    print("Motion pack: ",names.size()," / ",CLIPS.size()," clips, failures ",failures)
    quit(1 if failures else 0)
