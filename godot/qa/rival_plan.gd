extends SceneTree
## Headless. Repeatable first-pass and set snapshots plus an actual running
## defender. Use -- live 12 for optional point-by-point 6v6 diagnostics.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
const LEFT=Vector3(-3.22,Air.R,-4.19)
const RIGHT=Vector3(3.07,Air.R,-4.83)
const SHORT=Vector3(.28,Air.R,-2.36)
const CENTER=Vector3(.16,Air.R,-6.93)
var g=Rally.new()
var failures:=0
var checks:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,msg:String)->void:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",msg)

func swing(at:Vector3,move:String="spike",repeat:bool=false,team:int=0)->void:
    var start:=Vector3(.0,3.3,.48 if team==0 else -.48)
    at.y=Air.R
    var spin:=Vector3(-6.,.1,.2)
    var v:=Air.pass_speed(start,at,.42,spin)
    g.phase="live"
    g.last_team=team
    g.last_touch=3+team*6
    g.last_kind=move
    g.ball.hold(start)
    if not repeat:g.ball.flight_id+=1
    g.cpu.observe(g,v,spin,"dig")

func first_pass()->void:
    var start:=Vector3(.15,1.,5.46)
    var spin:=Vector3(2.1,.65,-1.2)
    g.phase="live"
    g.last_team=0
    g.last_touch=4
    g.touches=1
    g.last_kind="dig"
    g.ball.hold(start)
    g.ball.flight_id+=1
    g.cpu.observe(g,Air.pass_speed(start,Vector3(.91,2.04,1.48),1.35,spin),spin,"set",1)
    g.tactics.read_pass(g,.94)

func middle(launch:bool=false)->float:
    # Exactly the same set and roster for each read. Ball and defenders
    # start in the same places. Aim is deliberately not supplied.
    var start:=Vector3(.91,2.04,1.48)
    var spin:=Vector3(-2.33,1.42,.92)
    g.phase="live"
    g.last_team=0
    g.last_touch=1
    g.last_kind="set"
    g.touches=2
    g.ball.hold(start)
    g.cpu.set_release=Vector3(0.,3.03,.56)
    var v:=Air.pass_speed(start,g.cpu.set_release,.95,spin)
    if launch:
        g.ball_before=start
        g.ball.launch(v,spin)
    else:g.ball.flight_id+=1
    g.cpu.observe(g,v,spin,"spike",2)
    return g.cpu.assignments[g.cpu.wall[0]].x

func isolated()->void:
    var r=g.cpu.rival
    g.begin(9,"match",1,true)
    var far=g.zone_player(1,5)
    var near=g.zone_player(1,1)
    var neutral:=middle()
    var original:Vector3=g.cpu.support[far.uid]
    var central:Vector3=g.cpu.support[g.zone_player(1,6).uid]
    check(g.cpu.wall.size()==2 and r.press=="" and r.hint()=="","no initial read")
    swing(LEFT)
    swing(LEFT,"spike",true)
    swing(LEFT,"serve")
    swing(LEFT,"body")
    swing(-RIGHT,"spike",false,1)
    check(r.press=="" and r.streak==1 and r.reads==0,"one flight, no service/body/opponent read")
    check(is_equal_approx(neutral,middle()) and original==g.cpu.support[far.uid],"one shot cannot pull the defense")
    g.lineup()
    swing(LEFT)
    check(r.press=="left" and r.streak==2 and r.reads==1 and r.label()=="封左路" and r.hint()=="试打右路","left across rallies")
    first_pass()
    check(g.cpu.support[far.uid].x<original.x-1.,"already moving on the outlet pass")
    var locked:=middle()
    check(locked<neutral-.21 and g.cpu.wall.size()==2,"block shifts left")
    check(g.cpu.support[near.uid].z> -5.5 and g.cpu.support[far.uid].x<original.x-1.,"near coverage costs far court")
    check(g.cpu.support.has(g.zone_player(1,6).uid) and g.cpu.receiver==2,"no receiver reassignment")
    var risk:float=r.commitment(1.,0)
    check(r.commitment(.0,0)<risk and risk<r.commitment(2.,0) and risk<r.commitment(1.,1),"difficulty and specialty")
    g.shot_yaw=1.1
    g.shot_pitch=.32
    check(is_equal_approx(locked,middle()),"no pre-contact input read")
    swing(LEFT)
    check(r.streak==3 and r.reads==1 and r.commitment(1.,0)>risk,"one read, growing commitment")
    swing(RIGHT)
    check(r.press=="" and r.streak==1 and r.switches==1 and is_equal_approx(middle(),neutral),"first change vacates the read")
    swing(RIGHT)
    check(r.press=="right" and middle()>neutral+.18,"mirrored right read")
    swing(SHORT,"tip")
    swing(SHORT,"tip")
    middle()
    check(r.press=="short" and g.cpu.wall.size()==1 and r.hint()=="试压底线","peel leaves single block")
    check(g.cpu.support[g.zone_player(1,6).uid].z>central.z+1.,"short read opens baseline")
    swing(CENTER)
    swing(CENTER)
    middle()
    check(r.press=="center" and g.cpu.support[far.uid].x<original.x-.6,"wings pinch the center")
    check(r.reads==4 and r.switches==3,"read and counter totals")
    swing(Vector3(5.1,Air.R,-6.2))
    check(r.press=="" and r.streak==0 and r.switches==3,"miss is not a counter")
    swing(LEFT)
    g.last_was_net=true
    g.touches=2
    g.ball.flight_id+=1
    g.cpu.rebound(g,Vector3(-6.,0.,-11.),Vector3.ZERO)
    check(r.streak==1 and r.press=="","hardware rebound never counts twice")
    g.last_was_net=false
    g.begin(9,"match",1)
    check(r.reads==0 and r.switches==0 and r.label()=="","match reset")
    for disabled in ["networked","learning","running_lesson","spike","set","block","receive"]:
        if disabled in g.DRILLS:g.mode=disabled
        else:g.set(disabled,true)
        swing(LEFT)
        swing(LEFT)
        check(r.streak==0 and r.reads==0 and not r.enabled(g),disabled+" isolation")
        if disabled in g.DRILLS:g.mode="match"
        else:g.set(disabled,false)

func running_defender()->void:
    g.begin(9,"match",1,true)
    # Use a 5-zone defender already on the wing. In the opening rotation
    # the opposite hides behind the libero, inside the shifted target.
    g.rotations[1]=1
    g.lineup()
    swing(LEFT)
    swing(LEFT)
    var far=g.zone_player(1,5)
    var start:Vector3=far.position
    middle(true)
    check(start.x>g.cpu.support[far.uid].x+.9,"real open space for a leftward shift")
    var prev:=start
    var step:=.0
    for i in 48:
        await physics_frame
        step=maxf(step,far.position.distance_to(prev))
        prev=far.position
    print("Defender from ",start.snappedf(.01)," to ",far.position.snappedf(.01)," max step ",snappedf(step,.001))
    check(g.phase=="live" and g.cpu.receiver==2 and far.position.x<start.x-.78 and step<.08,"visible motor steps before swing")

func service_error(rank:float,kind:String)->float:
    # Hold the ball, launch parameters, roster and random draws constant.
    # Compare only the sideways error of the receiver's *foot target*.
    g.begin(9,"match",1,true)
    g.rng.seed=22883
    g.cpu.tour_rank=rank
    g.phase="live"
    g.last_team=0
    g.last_kind=kind
    g.last_touch=0
    g.ball.hold(Vector3(1.05,2.87,8.94))
    var spin:=Vector3(-13.,.87,0.)
    var v:=Air.pass_speed(g.ball.position,Vector3(.03,Air.R,-5.89),1.34,spin)
    var err:=.0
    for i in 24:
        g.ball.flight_id+=1
        g.cpu.observe(g,v,spin,"dig")
        if g.cpu.duty!="dig":return INF
        err=maxf(err,absf(g.cpu.stance.x-g.cpu.predicted.x))
    return err

func service()->void:
    var rookie:=service_error(.0,"serve")
    var live_ball:=service_error(.0,"spike")
    var middle_rank:=service_error(1.,"serve")
    check(rookie<.48 and live_ball>.69 and live_ball<.85 and rookie>middle_rank,"rookie read narrows on service only")
    check(is_equal_approx(service_error(1.,"spike"),middle_rank) and service_error(2.,"serve")==.0,"advanced estimate unchanged")

func styles()->void:
    var data:=[]
    var tips:=[]
    for style in 5:
        g.begin(9,"match",1,true)
        g.rng.seed=9417
        g.cpu.tactic=style
        var totals:=[0,0,0,0]
        for i in 240:
            var side:float=1. if i%2 else -1.
            g.ball.hold(Vector3(side*3.27,3.04,-.59))
            var at:Vector3=g.cpu.open_lane(g,g.athletes[9],false)
            if at.x*side< -2.4:totals[0]+=1
            if at.x*side>2.4:totals[1]+=1
            if at.z>6.7:totals[2]+=1
            if at.z<4.:totals[3]+=1
        data.append(totals)
        g.last_team=1
        g.last_touch=7
        g.last_kind="set"
        g.phase="live"
        g.ball.hold(Vector3(-.91,2.04,-1.48))
        g.cpu.set_release=Vector3(3.23,3.02,-.52)
        var spin:=Vector3(2.33,1.42,.92)
        var v:=Air.pass_speed(g.ball.position,g.cpu.set_release,1.14,spin)
        var count:=0
        g.rng.seed=5503
        for i in 240:
            g.ball.flight_id+=1
            g.cpu.observe(g,v,spin,"spike",9)
            if g.cpu.held_action=="tip":count+=1
        tips.append(count)
        print("Tactic ",style," cross/line/deep/steep ",totals," / 240 candidate targets. Tips on close sets ",count," / 240")
    check(data[1][0]>data[0][0]+35 and data[2][1]>data[0][1]+35 and data[4][2]>data[0][2]+35,"distinct school shot tendencies")
    check(tips[3]>tips[0]+40 and tips[3]<235,"short specialist mixes tips with full swings")
    check(data[0][3]>5 and data[0][3]<140,"balanced side mixes depth")

func live(limit:int,skill:float,seed_value:int)->void:
    var lengths:=[0,0,0,0]
    var times:Array[float]=[]
    var home_services:=0
    var unreturned:=0
    var aces:=0
    for style in 5:
        g.begin(9,"match",1,true)
        g.rng.seed=seed_value
        g.cpu.tour_rank=skill
        g.cpu.tactic=style
        g.goal=limit+4
        var points:=0
        var hits:=0
        var four:=0
        var attacks:=0
        var tips:=0
        var deep:=0
        var band:=0
        var across:=0
        var line:=0
        var start:=.0
        var home_serve:=false
        for i in limit*4000:
            await physics_frame
            for e in g.events:
                if e.tag=="touch":
                    hits+=1
                    if e.move=="serve":
                        start=g.clock
                        home_serve=e.id<6
                        if home_serve:home_services+=1
                    if e.id>=6 and e.move in ["spike","tip"]:
                        attacks+=1
                        var q:Vector3=Air.path(e.at,e.v,e.spin).p
                        if e.move=="tip":tips+=1
                        if q.z>6.5:deep+=1
                        if q.z>=3. and q.z<=4.:band+=1
                        if absf(e.at.x)>1.5 and absf(q.x)>1.5:
                            if q.x*e.at.x<0.:across+=1
                            else:line+=1
                if e.tag=="point":
                    points+=1
                    if e.winner==0 and home_serve and g.touch_total<=3:
                        if g.touch_total==1:aces+=1
                        unreturned+=1
                    times.append(snappedf(g.clock-start,.01))
                    var bin:=0 if g.touch_total<=4 else 1 if g.touch_total<=10 else 2 if g.touch_total<=18 else 3
                    lengths[bin]+=1
                    if g.touch_total==4:four+=1
            g.events.clear()
            if points>=limit:break
        print("6v6 style=",style," score=",g.score," contacts=",hits," four=",four," away attacks=",attacks," cross/line/tip/deep/3-4m=",[across,line,tips,deep,band]," reads/changes=",[g.cpu.rival.reads,g.cpu.rival.switches])
        check(points==limit and attacks>0,"6v6 continued for style "+str(style))
    times.sort()
    if not times.is_empty():
        print("Skill ",skill," seed ",seed_value," hits <=4 / 5–10 / 11–18 / >18 ",lengths," serve-to-point seconds median / p90 / max ",[times[times.size()>>1],times[floori(times.size()*.90)],times[-1]])
        print("Home serves ",home_services," direct aces ",aces," points before a three-touch response ",unreturned)

func run()->void:
    root.add_child(g)
    g.setup_world(false,7731)
    isolated()
    service()
    styles()
    await running_defender()
    var args:=OS.get_cmdline_user_args()
    if "live" in args:
        var limit:=clampi(int(args[1]),4,120) if args.size()>1 else 12
        var skill:=clampf(float(args[2]),.0,2.) if args.size()>2 else 1.
        await live(limit,skill,int(args[3]) if args.size()>3 else 7337)
    print("Rival checks ",checks," failures ",failures)
    quit(1 if failures else 0)
