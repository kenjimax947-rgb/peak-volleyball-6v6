extends SceneTree
## Integration through the same motor, input and Jolt collision world used
## in a match. Only starting locations and the seed are part of the fixture.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g=Rally.new()
var failures:=0
var seen:=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,why:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",why)
func trial(x:float,z:float,jump:float,hit:float,yaw:float,angle:float,style:String,move:Vector3)->Dictionary:
    g.rng.seed=8086
    g.begin(9,"spike",1,false)
    g.shot_yaw=yaw
    g.shot_pitch=angle
    # Choose a coach's exercise independently of the hitter. These
    # mechanics fixtures specify an arbitrary fixed release destination.
    g.cpu.routes.drill_foot=Vector3(x,0,z)
    g.human.reset_at(Vector3(x,.002,z))
    await physics_frame
    g.command("main")
    var predicted:Vector3=g.cpu.predicted
    var target:Vector3=g.cpu.stance
    var jumped:=false
    var swung:=false
    var peak:=0.
    var sampled:=false
    var at_eta:=Vector3.INF
    var path:=g.ball.position as Vector3
    var closest:=INF
    var action:=""
    var start_time:float=g.clock
    for i in 660:
        await physics_frame
        var eta:float=g.cpu.arrival-g.clock
        g.manual_dir=move
        if not jumped and jump>0. and eta<=jump:
            jumped=g.command("jump")
        if not swung and hit>0. and eta<=hit:
            swung=g.command(style)
        if not sampled and g.clock-start_time>=.45:
            path=g.ball.position
            sampled=true
        if at_eta==Vector3.INF and eta<=.01:at_eta=g.ball.position
        if g.human.action in ["spike","tip"]:
            for k in [6,7,8]:
                closest=minf(closest,g.human.joints_now[k].distance_to(g.ball.position))
        if g.human.position.y>peak:peak=g.human.position.y
        if g.phase=="dead":break
    var info:Dictionary=g.strike_log[0] if g.strike_log.size() else {}
    var success:bool=info.get("move","") in ["spike","tip"]
    if success and "detail" in OS.get_cmdline_user_args():
        print("    ",info.take," part ",info.part," offset ",info.offset," strain ",snapped(info.strain,.01)," hand ",info.hand," normal ",info.normal)
    print(Vector2(x,z)," eta ",jump," / ",hit," ",style," raw ",predicted.snapped(Vector3.ONE*.01)," peak ",snapped(peak,.01)," contact ",info.get("at","--")," min ",snapped(closest,.001)," ",info.get("v",Vector3.ZERO).snapped(Vector3.ONE*.1)," ",g.outcome," @ ",g.last_floor.snapped(Vector3.ONE*.01))
    return {"spot":predicted,"path":path,"peak":peak,"success":success,"data":info,"winner":g.winner,"floor":g.last_floor,"cause":g.outcome,"net":g.last_was_net,"target":target}
func run()->void:
    root.add_child(g)
    g.setup_world(false,8086)
    var no:=Vector3.ZERO
    var rest=await trial(-3.3,1.,-1,-1,0.,-.16,"main",no)
    var left=await trial(-3.3,1.,.469,.136,0.,-.16,"main",no)
    var right=await trial(3.1,1.4,.469,.136,0.,-.16,"main",no)
    var pipe=await trial(-2.,5.9,.469,.136,0.,.082,"main",no)
    var soft=await trial(-3.3,1.,.469,.117,0.,-.13,"alt",no)
    var hard=await trial(-3.3,1.,.469,.136,0.,-.183,"power",no)
    var escape=await trial(-3.3,1.,.469,.136,0.,-.16,"main",Vector3.RIGHT)
    var no_swing=await trial(-3.3,1.,.469,-1,0.,-.16,"main",no)
    var too_early=await trial(-3.3,1.,.72,.38,0.,-.16,"main",no)
    var too_late=await trial(-3.3,1.,.18,.032,0.,-.16,"main",no)
    var cut=await trial(-3.3,1.,.469,.136,-.36,-.17,"cut",no)
    var high=await trial(-3.3,1.,.469,.136,0.,.147,"main",no)
    var low=await trial(-2.,3.4,.469,.136,0.,-.28,"main",no)
    check(rest.peak<.03 and not rest.success,"no forced jump")
    check(left.spot.distance_to(right.spot)>5. and pipe.spot.z>4.8,"left pin, right pin and back row set locations")
    check(left.success and right.success and pipe.success,"arbitrary launch sites")
    check(not no_swing.success and not escape.success and not too_early.success,"no ghost hits")
    if too_late.success:
        # The tighter set can rebound from the mesh into the hitter before
        # reaching the floor. Both outcomes still require a physical touch.
        # The hand can be above the tape, then the ball drops before the
        # net plane. Require both an obstructed flight and a Jolt net hit.
        var arc:=Air.outgoing(too_late.data.at,too_late.data.v,too_late.data.spin)
        check(too_late.data.gap<=.0001 and arc.cross and arc.net.y-Air.R<2.43 and too_late.net,"late contact hits net below tape")
        check(too_late.winner==1 and too_late.cause in ["触网落地","连击"],"failed late swing cannot score")
    check(escape.path.distance_to(rest.path)<.02,"ball not tethered after release")
    check(cut.success and cut.data.spin.y>10.,"cut with aim")
    check(hard.success and soft.success and soft.data.v.length()+6.<left.data.v.length() and left.data.v.length()<hard.data.v.length(),"tip and power action")
    check(pipe.winner==0,"back-court attack can clear the net")
    check(high.cause=="出界" and low.cause=="触网落地","no guaranteed landing")
    print("Free movement failures: ",failures)
    quit(1 if failures else 0)
