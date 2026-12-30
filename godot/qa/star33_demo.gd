extends "res://qa/clutch_live.gd"
## Real, seeded inputs for the short 3.3 movie. No injected point, ball,
## rotation, movement, spawn or camera transform. Cue lines give frame IDs.
var relief_seen:=false
var call_shown:=false
var first_receive:=-1
var angle_shown:=false
var first_down:=-1

func cue(label:String)->void:
    print("CUE ",Engine.get_process_frames()," ",label," ",g.score," #",g.jersey," ",g.phase)

func hold(n:int)->void:
    for i in n:await process_frame

func use(id:String)->void:
    if DisplayServer.get_name()=="headless":g.menu_action(id)
    else:await ui(id)

func run()->void:
    report=false
    var args:=OS.get_cmdline_user_args()
    await setup()
    g.rng.seed=714238 if args.is_empty() else int(args[0])
    g.clutch._rng.seed=60334
    cue("lobby")
    await hold(74)
    tap(KEY_R)
    tap(KEY_DOWN)
    cue("middle")
    await hold(75)
    await use("swap_2")
    check(g.roster.starters[2]==16,"14 replaces 03")
    cue("replace")
    await hold(71)
    tap(KEY_T)
    tap(KEY_3)
    cue("setter-six")
    await hold(96)
    tap(KEY_RIGHT)
    cue("setter-five")
    await hold(72)
    tap(KEY_ESCAPE)
    await use("shirt18")
    check(g.jersey==18,"libero follows his slot")
    await hold(43)
    tap(KEY_V)
    cue("cup")
    await hold(71)
    tap(KEY_RIGHT)
    await hold(33)
    tap(KEY_LEFT)
    await hold(35)
    g.rng.seed=714238 if args.is_empty() else int(args[0])
    tap(KEY_ENTER)
    await physics_frame
    if not g.third_person:tap(KEY_F5)
    tap(KEY_9)
    check(g.clutch.playing and g.serving() and g.jersey==14,"actual reserve serves")
    cue("service")
    var last_fid:=-1
    steps=0
    while g.phase!="end" and steps<26000:
        await physics_frame
        steps+=1
        num=g.jersey
        if previous!=g.phase:
            previous=g.phase
            if g.phase=="dead":
                count+=1
                if not g.reception.changes(g,0).is_empty():
                    cue("change")
                    if first_down<0:first_down=count
                cue("point-"+str(count))
            if g.phase=="ready":
                cue("ready")
                if g.jersey==18 and not relief_seen:
                    check(g.human.zone==1 and g.field_starters[g.active]==16,"real 1-zone replacement")
                    first_receive=count
                    relief_seen=true
                    cue("L-on")
                    tap(KEY_7)
                elif relief_seen and not call_shown:
                    walk(Vector3.ZERO)
                    tap(KEY_ESCAPE)
                    tap(KEY_0+g.athletes[3].zone)
                    check(g.jersey==9,"pause and take outside")
                    call_shown=true
                    cue("outside")
                    if g.third_person:tap(KEY_F5)
                    tap(KEY_8)
        if g.phase=="end":break
        if last_fid!=g.ball.flight_id and g.last_touch>=0:
            last_fid=g.ball.flight_id
            if g.last_touch==g.active:cue("own-"+g.last_kind)
        if g.serving() and g.phase=="ready":
            if g.phase_time<.46:continue
            if g.phase_time<1.18:
                if g.plan.lane==0:tap(KEY_1 if serve_count%2==0 else KEY_3)
                continue
        if g.phase=="live" and g.focus and not angle_shown:
            cue("aim")
            angle_shown=true
        drive()
    cue("end")
    check(g.phase=="end" and g.report.scores.size()==count,"real points in the report")
    check(g.clutch.points_played(g.score)==count and g.report.best_index in range(1,count+1),"actual rally number")
    check(relief_seen and first_down==first_receive,"service turn became L at the next whistle")
    check(call_shown,"attacker selected from rotation")
    print("Demo points ",count," attempts ",calls," shots ",struck," score ",g.score)
    await hold(113)
    await finish_fixture()
