extends SceneTree
## Sample actual 120 Hz transitions, including leaving the approach lane,
## early/late jumps and a second press during recovery.
const Game=preload("res://rally.gd")
const Stroke=preload("res://spike_motion.gd")
const Air=preload("res://air.gd")
const Touch=preload("res://touch.gd")
var g=Game.new()
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,why:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",why)
func exercise(jump_before:float,style:String,number:int,stop_reading:bool=false)->Dictionary:
    g.begin(9,"spike")
    var p=g.human
    p.attack=Stroke.new()
    p.attack._sequence=number
    p.reset_at(Vector3(.0,.003,4.))
    g.set_physics_process(false)
    var peak:=.0
    var before:=.0
    var longest:=.0
    var jump_step:=.0
    var worst:=.0
    var lock:=false
    var peak_at:=.0
    var pose:=Vector3.ZERO
    var shoulder:=Vector3.ZERO
    var trace:=[]
    var count:=0
    var took_off:=false
    var started:=false
    var landed_early:=false
    var dt:=1./120.
    for tick in 207:
        var eta:float=.95-dt*tick
        p.attack.approach_eta=INF if stop_reading and eta<=.5334 else eta
        var jumped:=false
        if not took_off and eta<=jump_before:
            took_off=p.jump()
            jumped=took_off
        if took_off and not started and eta<=(.117 if style=="alt" else .136):
            var point:Vector3=p.position+Vector3(.25,2.15,-.402)
            started=p.start_move("tip" if style=="alt" else "spike",point,style)
        if started and p.airborne and not lock and p.swing>.242:
            lock=true
            check(not p.start_move("spike",p.position+Vector3.UP*2.1),"one arm swing per jump")
        # The motor may land on the step crossing .242. In that case
        # there was no airborne tick on which to attempt a second swing.
        var crossing:bool=started and p.airborne and p.swing<=.242
        var old:Vector3=p.joints_now[7]
        p.update_motor(dt)
        if crossing and not p.airborne:landed_early=true
        var step:float=p.joints_now[7].distance_to(old)
        if jumped:jump_step=step
        if step>peak:
            peak=step
            peak_at=eta
        if eta>.18:before=maxf(before,step)
        if p.action in ["spike","tip"]:
            var j:Array=p.model.joints
            for i in [3,6]:
                var a:float=j[i].origin.distance_to(j[i+1].origin)
                var b:float=j[i+1].origin.distance_to(j[i+2].origin)
                worst=maxf(worst,maxf(absf(a-.313),absf(b-.287)))
            longest=maxf(longest,j[6].origin.distance_to(j[8].origin))
            count+=1
        if eta<.25 and eta>-.18:
            trace.append(p.model.joints[8].origin)
        if eta<.21 and pose==Vector3.ZERO:
            pose=p.model.joints[8].origin
            shoulder=p.model.joints[6].origin
        check(Air.horizontal(p.position-Vector3(0,0,4)).length()<.001,"no lateral movement")
    print(style," #",number," jump ",jump_before," step at plant ",snapped(jump_step,.001)," max windup ",snapped(before,.001)," peak ",snapped(peak,.001)," at eta ",snapped(peak_at,.001)," max arm ",snapped(longest,.001)," length error ",worst)
    check(jump_step<.19 and before<.194,"smooth plant through early and late take-off")
    check(peak<.247,"no wrist snap")
    if jump_before>0.:
        check((lock or landed_early) and count>40,"full swing completed without a second strike")
        if absf(jump_before-.47)<.001:check(lock,"standard timing exercised the airborne lock")
        check(longest<=.601 and worst<.001,"elbow, wrist and hand stay connected")
    return {"pose":pose-shoulder,"trace":trace,"clip":p.attack.take}
func run()->void:
    root.add_child(g)
    g.setup_world(false,2441)
    await physics_frame
    g.begin(9,"spike")
    var hitter=g.human
    hitter.prev[6]=Vector3(0,2.,0)
    hitter.joints_now[6]=Vector3(0,2.,-.08)
    for surface in ["spike","tip"]:
        var behind:=Touch.probe(hitter,Vector3(0,2.,.12),Vector3(0,1.97,.12),1./120.,surface)
        var ahead:=Touch.probe(hitter,Vector3(0,2.,-.183),Vector3(0,1.97,-.183),1./120.,surface)
        check(behind.is_empty() and not ahead.is_empty(),"only a closing hand can play the ball")
    var high:=exercise(.47,"main",0)
    var round_arm:=exercise(.47,"main",1)
    var repeat:=exercise(.47,"main",0)
    var separation:=.0
    for i in high.trace.size():
        check(high.trace[i].distance_to(repeat.trace[i])<.0001,"no random hand jitter")
        separation=maxf(separation,high.trace[i].distance_to(round_arm.trace[i]))
    check(separation>.085 and high.clip!=round_arm.clip,"two natural preparations for consecutive attacks")
    for spec in [[.5334,"main",0],[.605,"cut",1],[.425,"power",1],[.365,"alt",2],[.49,"alt",0],[-1.,"main",0]]:
        exercise(spec[0],spec[1],spec[2],spec[0]<0.)
    print("Repeated swing separation ",snapped(separation,.001)," m, failures ",failures)
    quit(1 if failures else 0)
