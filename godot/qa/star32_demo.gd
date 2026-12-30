extends "res://qa/quickplay.gd"
## Record with --fixed-fps 60 --write-movie. Inputs exercise the real game.
## Seed 12 yields a gold #9 on the tenth pull, with regular free tickets.
## Neither the save ledger nor any point or player location is edited.
func hold(n:int)->void:
    for i in n:await process_frame

func cue(label:String)->void:
    print("CUE ",Engine.get_process_frames()," ",label," ",g.score)

func run()->void:
    report=false
    game_seed=771829
    await setup()
    cue("home")
    await hold(99)
    tap(KEY_G)
    cue("scout")
    await hold(68)
    tap(KEY_RIGHT)
    await hold(49)
    tap(KEY_RIGHT)
    await hold(50)
    tap(KEY_RIGHT)
    await hold(52)
    g.scout._rng.seed=12
    tap(KEY_0)
    cue("pull")
    for i in 290:
        if g.market.page!="reveal":break
        await process_frame
    check(g.market.page=="result" and g.market.best==5 and g.market.highlight.shirt==9,"real free ten-pull")
    cue("result")
    await hold(119)
    tap(KEY_V)
    await hold(61)
    tap(KEY_LEFT)
    await hold(79)
    tap(KEY_K)
    await hold(47)
    tap(KEY_ENTER)
    check(g.jersey==9 and g.scout.wearing(9)==5,"wear exact kit")
    cue("worn")
    await hold(46)
    await ui("pose_1")
    await hold(27)
    var p:Vector2=g.screen.origin+Vector2(798.,350.)*g.screen.unit
    button(true,MOUSE_BUTTON_LEFT,p)
    for k in 92:
        motion((.0195 if k<46 else -.0195)/.0095,.0)
        await process_frame
    button(false,MOUSE_BUTTON_LEFT,p)
    await hold(18)
    tap(KEY_R)
    await ui("motion_demo")
    cue("action")
    await hold(89)
    tap(KEY_C)
    await hold(34)
    tap(KEY_SPACE)
    await hold(79)
    tap(KEY_ESCAPE)
    await hold(14)
    tap(KEY_ESCAPE)
    await hold(21)
    await ui("scout_exit")
    await hold(49)
    g.rng.seed=game_seed
    tap(KEY_ENTER)
    await physics_frame
    check(g.phase=="ready" and g.mode=="match" and g.human.model.uniform.get_shader_parameter("kit_style")==5,"wear in match")
    cue("match")
    var switched:=-1
    var logged:=-1
    while g.phase!="end" and steps<22000:
        await physics_frame
        steps+=1
        if g.phase!=previous:
            if g.phase=="dead":
                count+=1
                cue("point"+str(count))
            if g.phase=="ready":
                started=false
                cue("serve"+str(count+1))
            previous=g.phase
        if g.phase=="end":break
        if count in [2,3] and g.phase=="ready" and g.phase_time>.19 and switched!=count:
            switched=count
            tap(KEY_F5)
            cue("view")
        if logged!=g.ball.flight_id and g.last_touch==g.active:
            logged=g.ball.flight_id
            cue("hit_"+g.last_kind)
        drive()
    check(g.phase=="end" and g.report.scores.size()==count and count>=5,"real match completed")
    cue("report")
    await hold(115)
    tap(KEY_TAB)
    await hold(88)
    tap(KEY_TAB)
    await hold(88)
    tap(KEY_C)
    cue("highlight")
    check(g.replaying and g.report.playing,"best replay")
    for i in 1370:
        if not g.replaying:break
        await process_frame
    if g.replaying:tap(KEY_ESCAPE)
    cue("reviewed")
    await hold(51)
    tap(KEY_ESCAPE)
    await hold(80)
    cue("end")
    await finish_fixture()

