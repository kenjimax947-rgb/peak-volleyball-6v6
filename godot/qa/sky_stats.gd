extends "res://qa/fixture.gd"
## The same server and input before/after spending 100 points. Physically
## cross the net, not just the solver. Check the other role stats separately.
const Air=preload("res://air.gd")

func budget(n:int,index:int,add:bool)->void:
    train_to(n,index,TRAINED_RANKS[index] if add else 0)

func serving(style:String,level:int)->Dictionary:
    if g.phase!="menu":g.show_menu()
    g.menu_action("mode0")
    g.menu_action("shirt7")
    g.rng.seed=714238
    tap(KEY_ENTER)
    for i in 8:await physics_frame
    check(g.human.serve_hold and g.human.shirt_id==0,"opens on service")
    if style=="float":click(MOUSE_BUTTON_RIGHT)
    elif style=="cut":tap(KEY_Q)
    elif style=="tap":click()
    else:button(true)
    var prediction:=Vector3.INF
    var speed:=.0
    var landing:=Vector3.INF
    var net:=.0
    var spin:=Vector3.ZERO
    for i in 330:
        await physics_frame
        if style=="mid" and g.phase_time>=.338:button(false)
        if g.phase=="toss" and g.phase_time>.63:prediction=g.projected_shot().p
        if g.last_kind=="serve" and speed==.0:
            var s:Dictionary=g.strike_log.back()
            speed=s.v.length()
            spin=s.spin
            landing=Air.outgoing(s.at,s.v,s.spin).p
        if g.phase=="live" and g.ball.position.z<.0:
            net=g.ball.position.y
            break
        if g.phase=="dead":break
    button(false)
    var drift:=prediction.distance_to(landing)
    print("Serve ",style," level ",level,"  ",snapped(speed*3.6,.1)," km/h net ",snapped(net,.01)," at ",landing.snappedf(.01)," forecast error ",snapped(drift,.01)," w ",spin.snappedf(.1))
    check(speed>9. and net>2.5,"serve crossed "+style)
    check(drift<.48,"serve marker near landing "+style)
    if style=="float":check(spin.length()<4.36,"float stays float")
    return {"v":speed,"at":landing}

func serve_tests()->void:
    for style in ["tap","mid","full","float","cut"]:
        var base:=await serving(style,0)
        budget(7,4,true)
        var high:=await serving(style,100)
        budget(7,4,false)
        check(high.v>base.v*1.035,"faster "+style)
        check(base.at.distance_to(high.at)<.4,"same direction and depth "+style)
    var err:=Vector3(0.,2.64,8.9)
    var into_net:=Vector3(0.,-1.7,-16.)
    check(Air.faster_serve(err,into_net,Vector3(-13.,0,0),1.35)[0]==into_net,"no auto-correct on bad aim")

func second_ball()->void:
    # Compare an aim with and without the setter's precision upgrade.
    g.show_menu()
    g.begin(12,"set")
    var normal_middle:Vector3=g.cpu.set_target(g,g.athletes[2])
    budget(9,2,true)
    g.begin(12,"set")
    var p=g.human
    var to=g.athletes[3]
    var xz:=Air.horizontal(g.cpu.set_target(g,to))
    var baseline:=.0
    for lv in [0,200]:
        if lv:
            budget(12,7,true)
            g.lineup()
        var start:Vector3=p.position+Vector3(0.,1.04,-.41)
        g.ball.hold(start)
        g.rng.seed=619534
        g.shot_yaw=.0
        g.shot_pitch=-.156
        var combo:Array=g.cpu.set_ball(g,p,to,.53)
        var error:=Air.horizontal(g.cpu.set_release).distance_to(xz)
        if not lv:baseline=error
        else:check(baseline>.02 and is_equal_approx(snapped(error/baseline,.001),.2),"reduced scatter")
        print("Setting scatter ",lv,"  ",snapped(error,.001))
        for move in ["set","dig","dive"]:
            g.last_kind=move
            g.last_team=0
            g.touches=2
            g.cpu.observe(g,combo[0],combo[1],"spike",to.uid)
            check(g.cpu.predicted.y>6.05 and g.cpu.receiver==to.uid and g.cpu.arrival-g.clock>1.3,"second touch "+move)
    var p2=g.athletes[2]
    check(g.cpu.set_target(g,p2).is_equal_approx(normal_middle) and p2.jump_level==0,"untrained middle keeps own reach")
    for i in 2:
        var athlete=g.athletes[4]
        if i:
            budget(11,6,true)
            g.lineup()
        check(athlete.start_move("dive",athlete.position+Vector3(3.9,0,0)),"dive launched")
        check(is_equal_approx(athlete.launch_v.length(),10.35 if i else 6.9),"dive acceleration ceiling")
    check(g.human.set_scatter<.21 and g.athletes[7].set_scatter==1.,"no away bonus")

func run()->void:
    await setup()
    await serve_tests()
    second_ball()
    done()
