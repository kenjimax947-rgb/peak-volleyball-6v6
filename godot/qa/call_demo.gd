extends "res://qa/sky_demo.gd"
## Record the production scene. AI games use no acting inputs; the human
## example uses only the normal R command. Levels are in a temporary profile.
var announced:=0
var seen_calls:={}
var last_id:=-1

func observe()->void:
    var info:Dictionary=g.tactics.call_hud(g)
    if info.is_empty():return
    if info.stage=="run" and last_id!=g.ball.flight_id:
        last_id=g.ball.flight_id
        var play:String=g.tactics.NAMES[info.route]
        marker("CALL "+play+" "+str(g.athletes[info.hitter].number())+" "+info.reason)
    if info.stage=="flight" and g.ball.flight_id!=last_id:
        last_id=g.ball.flight_id
        announced+=1
        seen_calls[info.route]=true
        marker("SET "+g.tactics.NAMES[info.route])

func watch()->void:
    caption("电脑对抗    /    二传临场指挥")
    g.rng.seed=714238
    g.begin(9,"match",1,true)
    g.third_person=true
    g.goal=25
    g.view.reset(g)
    var last_touch:=-1
    var floor:=-1
    marker("START")
    for tick in 14000:
        await physics_frame
        observe()
        if g.ball.flight_id!=last_touch and g.last_touch>=0:
            last_touch=g.ball.flight_id
            if g.last_kind in ["spike","tip","block"]:marker(("HOME" if g.last_team==0 else "AWAY")+" "+g.last_kind)
        if g.phase=="dead" and g.score[0]+g.score[1]!=floor:
            floor=g.score[0]+g.score[1]
            marker("POINT "+str(g.score))
            if seen_calls.size()>=4 or announced>=6:break
        if (seen_calls.size()>=4 and g.tactics.delivery>=0 and g.touches==3 or announced>=6) and g.last_team==0 and g.last_kind in ["spike","tip"]:break
    check(announced>=2 and seen_calls.size()>=2,"watch calls in a match")
    await pause_for(50)
    g.show_menu()
    caption("")

func train_block()->void:
    train_to(3,2,160)
    g.menu_action("assist0")
    g.menu_action("shirt3")
    g.menu_action("mode4")
    g.rng.seed=714238
    tap(KEY_ENTER)
    await pause_for(12)
    for i in 2:
        for k in 330:
            if g.phase=="ready":break
            await physics_frame
        check(g.attempts==i and g.phase=="ready","wait for next block")
        if not g.third_person:tap(KEY_F5)
        caption("3 号弹跳 160 级    /    "+("普通球" if i==0 else "高点扣球"))
        marker("NORMAL" if i==0 else "HIGH")
        await pause_for(54)
        tap(KEY_R)
        var contact:=false
        var left_floor:=false
        var reach:=.0
        var offscreen:=0
        for k in 760:
            await physics_frame
            if g.human.airborne and not left_floor:
                left_floor=true
                marker("JUMP")
            if g.human.airborne:
                reach=maxf(reach,g.human.joints_now[2].y)
            if g.phase=="live" and g.third_person and DisplayServer.get_name()!="headless":
                var screen:Vector2=g.view.camera.unproject_position(g.ball.position)
                if screen.y<0.:offscreen+=1
            if not contact and g.last_kind=="block" and g.last_touch==g.active:
                marker("BLOCK "+str(snappedf(g.strike_log.back().at.y,.01)))
                contact=true
            if g.phase=="dead":break
        marker("FLOOR "+g.outcome)
        print("RESULT trial ",i," contact ",contact," hands ",reach," offscreen ",offscreen)
        check(contact and (reach<3.3 if i==0 else reach>5.45),"block touch, hand height")
        check(offscreen==0,"frame high-ball arc")
        await pause_for(66)
    tap(KEY_F6)
    caption("")
    marker("REPLAY")
    check(g.replaying,"block replay")
    for k in 1500:
        await physics_frame
        if not g.replaying:break
    check(not g.replaying,"replay finished")

func run()->void:
    await setup()
    setup_banner()
    g.test_controls=true
    if "wallonly" not in flags:await watch()
    if "plays" not in flags:await train_block()
    marker("END")
    done()
