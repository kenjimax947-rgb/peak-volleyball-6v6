extends SceneTree
## Isolated rally fixtures. No menu, user profile or save files.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g=Rally.new()
var failures:=0
var cases:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,description:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",description)

func sample(p,setter,seed_value:int)->Array:
    g.rng.seed=seed_value
    var release:Vector3=g.ball.position
    var origin:=Vector3(-1.9*p.side,1.,5.8*p.side)
    var spin:=Vector3(2.1*p.side,.65,-1.2)
    g.phase="live"
    g.last_team=p.team
    g.last_kind="dig"
    g.ball.hold(origin)
    g.cpu.observe(g,Air.pass_speed(origin,release,1.29,spin),spin,"set",setter.uid)
    if p==g.human:
        check(g.approach_pending() and g.approach_target().is_finite(),"player sees the lane on first pass")
    g.ball.hold(release)
    check(g.cpu.routes.feet.has(p.uid),"attacker has a route from reception")
    var spot:Vector3=g.cpu.set_target(g,p,false)
    var launch:Array=g.cpu.set_ball(g,setter,p,.92)
    return [spot,launch[0],launch[1]]

func verify_match(p)->void:
    var role:int=p.shirt_id%6
    var front:bool=p.zone in [2,3,4]
    if p.shirt_id>=12 or role==1 or (not front and role in [2,5]):return
    var setter=g.athletes[6*p.team+1]
    var side:float=p.side
    g.ball.hold(Vector3(.74*side,2.04,1.47*side))
    var origin:Vector3=p.position
    var speed:Vector3=p.velocity
    var id:="team %d shirt %d zone %d"%[p.team,p.number(),p.zone]
    var fixed_seed:int=9024+cases
    var normal:=sample(p,setter,fixed_seed)
    var point:Vector3=normal[0]*Vector3(side,1.,side)
    if front:
        check(point.z>.35 and point.z<2.1,id+" front depth "+str(point))
        if role in [0,3]:check(point.x< -2.3,id+" outside to left pin "+str(point))
        if role==4:check(point.x>1.6,id+" opposite to right "+str(point))
        if role in [2,5]:check(absf(point.x)<1.9,id+" middle quick "+str(point))
    elif role in [0,3]:
        # The hitter reaches about 40 cm ahead of their feet.
        check(point.z+.41>=3.,id+" legal takeoff behind 3 m "+str(point))
    check(point.is_finite() and absf(point.x)<4.5 and point.y>2.43,id+" hittable set")
    for variation in ["position","velocity"]:
        p.position=Vector3(3.94*side,.003,8.3*side) if variation=="position" else origin
        p.velocity=Vector3.ZERO if variation=="position" else Vector3(-4.7,0,-3.8)*side
        var other:=sample(p,setter,fixed_seed)
        for i in 3:
            check(normal[i].distance_to(other[i])<.0001,id+" "+variation+" changed "+["target","velocity","spin"][i])
    p.position=origin
    p.velocity=speed
    cases+=1

func drill(off_route:bool)->Dictionary:
    g.rng.seed=25135
    g.begin(9,"spike")
    var feet:Vector3=g.approach_target()
    check(feet.is_finite(),"drill announced before release")
    if not feet.is_finite():return {}
    var away:=Vector3(-3.95 if feet.x>0. else 3.95,.003,7.85)
    g.human.reset_at(away if off_route else Vector3(feet.x,.003,feet.z))
    await physics_frame
    check(feet.distance_to(g.approach_target())<.001,"drill marker does not follow player")
    check(g.command("main") and g.phase=="live","manual feed allowed even when away")
    if g.phase!="live":return {}
    var contact:Vector3=g.cpu.predicted
    var duration:float=g.cpu.arrival-g.clock
    check(Air.horizontal(g.cpu.stance-feet).length()<.65,"drill set near promised lane")
    var jumped:=false
    var swung:=false
    for step in 550:
        await physics_frame
        if g.phase=="dead":break
        var eta:float=g.cpu.arrival-g.clock
        if not jumped and eta<=.469:jumped=g.command("jump")
        if not swung and eta<=.136:swung=g.command("main")
    check(jumped and swung and g.phase=="dead","drill jump, swing and landing")
    check((g.airborne_hits==0) if off_route else (g.airborne_hits==1),"physical contact depends on footwork, off route="+str(off_route))
    print("drill off_route=",off_route," announced=",feet," attack=",contact," duration=",duration," hits=",g.airborne_hits)
    return {"contact":contact,"duration":duration}

func run()->void:
    root.add_child(g)
    g.setup_world(false,9024)
    g.begin(9,"match")
    for rotation in 6:
        g.rotations=[rotation,rotation]
        g.lineup()
        for p in g.athletes:verify_match(p)
    check(cases>=42,"mirror sides and six rotations")
    var near:Dictionary=await drill(false)
    var far:Dictionary=await drill(true)
    if not near.is_empty() and not far.is_empty():
        check(near.contact.distance_to(far.contact)<.001,"drill does not follow hitter")
        check(absf(near.duration-far.duration)<.001,"drill does not wait in flight")
    print("Tactical cases ",cases," failures ",failures)
    quit(1 if failures else 0)
