extends RefCounted
## The platform turns as a unit. Both wrists share a centre and the elbows
## stay just short of lock, even when the pass is outside the receiver.

static func _aim(j:Array,k:int,direction:Vector3,amount:float)->void:
    var axis:Vector3=-j[k].basis.y.normalized()
    var rot:=Quaternion(axis,direction.normalized())
    j[k].basis=Basis(Quaternion.IDENTITY.slerp(rot,amount))*j[k].basis

static func _settle(j:Array,k:int,shift:Vector3)->void:
    # Re-bend in the authored knee plane while keeping the shoe planted.
    var hip:Vector3=j[k].origin+shift
    var ankle:Vector3=j[k+2].origin
    var line:=ankle-hip
    var d:=clampf(line.length(),.03,.8709)
    var axis:=line.normalized()
    var pole:Vector3=(j[k+1].origin-hip).slide(axis).normalized()
    var along:=(.445*.445-.426*.426+d*d)/(2.*d)
    var knee:=hip+axis*along+pole*sqrt(maxf(.0,.445*.445-along*along))
    _aim(j,k,knee-hip,1.)
    _aim(j,k+1,ankle-knee,1.)
    j[k].origin=hip
    j[k+1].origin=knee

static func apply(j:Array,t:float,weight:float,reach:Vector3)->void:
    if weight<.00001:return
    # Load the hips slightly before contact. The legs start the lift, then
    # the shoulders carry the joined hands up and out through the pass.
    var load:=smoothstep(-.11,-.045,t)*(1.-smoothstep(-.045,.015,t))
    var rise:=smoothstep(.003,.113,t)*(1.-smoothstep(.113,.23,t))
    var track:=weight*(1.-smoothstep(.048,.22,t))
    var shift:=Vector3(.23*reach.x,.32*reach.y,.28*reach.z)*track
    shift+=Vector3(.0,-.034*load+.031*rise,.019*load-.038*rise)*weight
    for k in [9,12]:_settle(j,k,shift)
    var pivot:Vector3=j[0].origin
    j[0].origin+=shift
    # The baked stance favours the lead foot. Square the platform at centre.
    var yaw:=(-.028-.97*reach.x)*track
    var pitch:=.86*reach.z*track+.068*rise*weight
    var turn:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
    for k in range(1,9):
        j[k].origin=pivot+shift+turn*(j[k].origin-pivot)
        if k!=2:j[k].basis=turn*j[k].basis

    var lock:=weight*(1.-smoothstep(.095,.215,t))
    var across:Vector3=(j[6].origin-j[3].origin).normalized()
    var forward:=Vector3.UP.cross(across).normalized()
    var up:=across.cross(forward)
    var angle:=-.425-.085*load+.282*smoothstep(-.006,.14,t)
    angle+=(1.24*reach.y-.52*reach.z)*track
    var out:=forward*cos(angle)+up*sin(angle)
    var width:float=j[6].origin.distance_to(j[3].origin)*.5-.042
    var distance:=sqrt(maxf(.0,.598*.598-width*width))
    var below:=forward*sin(angle)-up*cos(angle)
    # With .313 m and .287 m segments, a 598 mm span leaves ~24 mm
    # of elbow clearance. A small fixed bend avoids IK pole reversals.
    var along:=(.313*.313-.287*.287+.598*.598)/(2.*.598)
    var bend:=sqrt(.313*.313-along*along)
    for k in [3,6]:
        var side:=1. if k==6 else -1.
        var arm:=out*distance-side*across*width
        var upper:=arm.normalized()*along+below*bend
        _aim(j,k,upper,lock)
        _aim(j,k+1,arm-upper,lock)
        _aim(j,k+2,out-.14*side*across-.075*below,lock)
        j[k+1].origin=j[k]*Vector3(0,-.313,0)
        j[k+2].origin=j[k+1]*Vector3(0,-.287,0)
