extends SceneTree
## Sample the live pass, including the blend into and out of the baked pose.
const Athlete=preload("res://athlete.gd")
func _initialize()->void:call_deferred("run")

func run()->void:
    var p=Athlete.new()
    root.add_child(p)
    p.setup(1,false)
    var drift:=.0
    var bone_error:=.0
    var step:=.0
    var center:=Vector3.ZERO
    for x in [-.365,.0,.365]:
        for y in [-.24,.0,.21]:
            for z in [-.21,.0,.272]:
                p.reset_at(Vector3(.0,.003,4.))
                p.start_move("dig",p.to_global(Vector3(x,(.997+y)*p.model.scale.y,z-.598)))
                var last:Vector3=p.model.joints[8].origin
                for tick in range(-13,41):
                    p.swing=tick/120.
                    p._pose(1./120.,false)
                    var j:Array=p.model.joints
                    step=maxf(step,last.distance_to(j[8].origin))
                    last=j[8].origin
                    for k in [3,6,9,12]:
                        var upper:float=j[k].origin.distance_to(j[k+1].origin)
                        var lower:float=j[k+1].origin.distance_to(j[k+2].origin)
                        bone_error=maxf(bone_error,absf(upper-(.313 if k<9 else .445)))
                        bone_error=maxf(bone_error,absf(lower-(.287 if k<9 else .426)))
                    if absi(tick)<=4:
                        drift=maxf(drift,absf(j[8].origin.distance_to(j[5].origin)-.084))
                    if tick==0 and x==0. and y==0. and z==0.:
                        center=(j[5].origin+j[8].origin)*.5
    print("pass centre ",center," wrist drift ",drift," bone error ",bone_error," peak step ",step)
    var ok:=drift<.001 and bone_error<.001 and step<.16 and center.distance_to(Vector3(0,.83,-.606))<.025
    quit(0 if ok else 1)
