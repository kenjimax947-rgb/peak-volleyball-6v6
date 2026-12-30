extends SceneTree
## Independent first-person attacker fixture. Only the initial placement and
## command times vary. Never update the body or the ball once the set starts.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g=Rally.new()
var failures:=0

func _initialize()->void:
    call_deferred("run")

func check(ok:bool,what:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",what)

func sample(p)->Dictionary:
    var joints:Array=p.model.joints
    var hip:Vector3=joints[0].origin
    return {"rotation":joints[1].basis.orthonormalized().get_rotation_quaternion(),
        "hand":p.model.to_local(p.joints_now[7])-hip,
        "shoulder":joints[6].origin-hip,"elbow":joints[7].origin-hip,
        "spine":(joints[1]*Vector3(0,.47,0))-hip,"balance":joints[5].origin-hip}

func trial(label:String,offset:Vector3,jump_at:=.469,hit_at:=.136)->Dictionary:
    g.rng.seed=25135
    g.begin(9,"spike")
    g.shot_yaw=0.
    g.shot_pitch=-.16
    var p=g.human
    # Isolate the position experiment from the two alternating wind-ups.
    # qa/stroke_runtime.gd exercises consecutive jumps separately.
    p.attack=Rally.Athlete.Stroke.new()
    var origin:Vector3=g.approach_target()+offset
    p.reset_at(origin+Vector3.UP*.003)
    await physics_frame
    check(g.command("main"),label+" call")
    var predicted:Vector3=g.cpu.predicted
    var arrival:float=g.cpu.arrival
    var released:float=g.clock
    var flight:Array[Vector3]=[]
    var samples:=[]
    var jump:=false
    var swing:=false
    var drift:=0.
    var span:=0.
    for tick in 480:
        await physics_frame
        var eta:float=arrival-g.clock
        if not jump and eta<=jump_at:jump=g.command("jump")
        if not swing and eta<=hit_at:swing=g.command("main")
        drift=maxf(drift,Air.horizontal(p.position-origin).length())
        if flight.size()<3 and g.clock-released>=.315*(flight.size()+1):flight.append(g.ball.position)
        if swing and p.action=="spike":
            var pose:=sample(p)
            span=maxf(span,pose.hand.distance_to(pose.shoulder))
            # Compare the later follow-through after the wrist reach fades.
            if samples.size()<3 and p.swing>=[-.06,0.,.25][samples.size()]:samples.append(pose)
        if g.phase=="dead" and samples.size()==3:break
    var contact:Dictionary={}
    for hit in g.strike_log:
        if hit.id==g.active and hit.move=="spike":
            contact=hit
            break
    check(jump and swing and g.phase=="dead",label+" issued actions and completed rally")
    check(drift<.01,label+" no horizontal pulling")
    check(span<.8,label+" plausible shoulder to hand distance")
    check(flight.size()==3,label+" pre-impact flight")
    check(samples.size()==3,label+" swing samples")
    if not contact.is_empty():
        check(contact.gap<=.0002,label+" no separated contact")
    var velocity:Vector3=contact.get("v",Vector3.ZERO)
    print(label," feet ",origin.snapped(Vector3.ONE*.01)," at ",contact.get("at","miss")," speed ",snapped(velocity.length(),.01)," m/s floor ",g.last_floor.snapped(Vector3.ONE*.01)," drift ",snapped(drift,.001)," max span ",snapped(span,.001))
    if samples.size()==3:
        print("   relative hand ",samples[1].hand.snapped(Vector3.ONE*.001)," shoulder ",samples[1].shoulder.snapped(Vector3.ONE*.001)," chest ",samples[1].spine.snapped(Vector3.ONE*.001)," follow ",samples[2].hand.snapped(Vector3.ONE*.001))
    return {"hit":not contact.is_empty(),"flight":flight,"target":predicted,"poses":samples,"speed":velocity.length()}

func run()->void:
    root.add_child(g)
    g.setup_world(false,25135)
    var base:=await trial("center",Vector3.ZERO)
    check(base.hit,"centered spike reaches ball")
    print("Baseline set ",base.target," path ",base.flight)
    var maximum:={"hand":0.,"shoulder":0.,"spine":0.,"balance":0.,"elbow":0.}
    var follow:=.0
    var twist:=.0
    var nearby_hits:=0
    var strained:=0
    for spec in [["left",-.24,0.],["right",.24,0.],["near",0.,-.18],["deep",0.,.18],["wide",.53,0.],["far",-1.55,0.],["far_back",0.,1.9],["early",0.,0.,.72,.38],["late",0.,0.,.18,.032]]:
        var timed:bool=spec.size()==5
        var row:=await trial(spec[0],Vector3(spec[1],0,spec[2]),spec[3] if timed else .469,spec[4] if timed else .136)
        check(base.target.distance_to(row.target)<.001,spec[0]+" target unchanged")
        for i in mini(base.flight.size(),row.flight.size()):
            check(base.flight[i].distance_to(row.flight[i])<.003,spec[0]+" ball follows original flight")
        if spec[0] in ["far","far_back","early"]:check(not row.hit,spec[0]+" no ghost spike")
        if spec[0] not in ["left","right","near","deep"]:continue
        if row.hit:
            nearby_hits+=1
            if row.speed<base.speed-.6:strained+=1
        if base.poses.size()!=3 or row.poses.size()!=3:continue
        for phase in [0,1]:
            twist=maxf(twist,rad_to_deg(base.poses[phase].rotation.angle_to(row.poses[phase].rotation)))
        for key in maximum:
            for phase in [0,1]:
                maximum[key]=maxf(maximum[key],base.poses[phase][key].distance_to(row.poses[phase][key]))
        for key in ["hand","elbow","shoulder"]:
            follow=maxf(follow,base.poses[2][key].distance_to(row.poses[2][key]))
    print("Relative deviations from centered pose (m) ",maximum," follow ",follow," twist degrees ",twist," adjacent hits ",nearby_hits," / 4")
    check(nearby_hits>=1,"some close off-center sets remain reachable")
    check(strained==nearby_hits,"stretched swings lose power")
    check(maximum.hand>.055,"hand route varies with set")
    check(twist>1. or maximum.balance>.035,"torso turns or balancing arm adapts beyond a wrist shift")
    check(follow>.01,"swing follow-through adapts")
    print("Reach failures: ",failures)
    quit(1 if failures else 0)
