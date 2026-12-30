extends "res://qa/play.gd"
func run()->void:
    await setup()
    await grab("G-menu")
    await ui("shirt3")
    check(g.jersey==3,"pick 3")
    await grab("G-menu3")
    await ui("preview")
    g.stage_time=1.24
    await grab("G-preview")
    await ui("preview")
    root.size=Vector2i(800,450)
    await ui("help")
    await grab("G-help")
    await ui("dismiss")
    await ui("settings")
    await ui("length11")
    check(g.match_length==11,"settings")
    await grab("G-settings")
    await ui("length5")
    await ui("dismiss")
    await ui("mode2")
    await ui("shirt12")
    await grab("G-small")
    root.size=Vector2i(1024,768)
    await ui("shirt7")
    await ui("mode0")
    await grab("G-four")
    await ui("start")
    check(g.jersey==7 and g.phase=="ready","game start")
    await grab("G-first")
    tap(KEY_ESCAPE)
    check(g.paused_play,"esc")
    await grab("G-pause")
    await ui("back")
    root.size=Vector2i(1280,720)
    await ui("shirt9")
    root.size=Vector2i(800,450)
    await ui("preview")
    g.stage_time=1.51
    await grab("G-showcase")
    var player=g.human
    var fingers:Vector3=player.model.to_global(player.model.joints[8]*Vector3(0,-.145,0))
    check(g.screen._world(fingers).y>101.,"gallery fingers below top row of controls")
    g.stage_time=2.785
    await grab("G-land")
    var sole:Vector3=player.model.to_global(player.model.joints[11].origin-Vector3.UP*.096)
    check(g.screen._world(sole).y<725.,"gallery feet above name card")
    for i in 5:
        check(g.preview_index()==i,"gallery motion "+str(i))
        await ui("next_stroke")
    check(g.preview_index()==0,"gallery wraps")
    await ui("preview")
    root.size=Vector2i(1280,720)
    await ui("mode1")
    await ui("feed2")
    await ui("defense")
    await grab("G-practice")
    check(g.feed_style==2 and g.training_defense,"drill choice")
    await ui("defense")
    await ui("feed0")
    await ui("start")
    check(g.mode=="spike","spike drill")
    await grab("G-ready")
    var destination:Vector3=g.approach_target()
    check(destination.is_finite(),"ready attack marker")
    for steer in 165:
        await physics_frame
        var remaining:=Air.horizontal(destination-g.human.position)
        walk(remaining)
        if remaining.length()<.11 and g.human.velocity.length()<.43:break
    for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT]:key(k,false)
    check(Air.horizontal(destination-g.human.position).length()<.19,"approach to left wing")
    await grab("G-arrived")
    click()
    var jumped:=false
    var swung:=false
    for t in 800:
        await physics_frame
        var eta:float=g.cpu.arrival-g.clock
        if not jumped and eta<=.47:
            tap(KEY_SPACE)
            jumped=true
        if jumped and g.focus and not swung and eta<=.23:
            # This tight set still clears the net at -0.34 radians. Drive
            # well below the top tape, then lift by the matching amount.
            motion(68.,194.)
            await grab("G-aim")
            var frame:Vector2=g.screen._world(g.ball.position)
            check(Rect2(32,32,1536,836).has_point(frame),"the ball is in frame while aiming")
            var low:Dictionary=g.projected_shot()
            check(low.cross and low.clearance<0. and not g.view.aim_valid and g.view.warning_mark.visible,"low swing warns about net")
            motion(0.,-205.)
            await grab("G-target")
            check(g.projected_shot().clearance>0. and g.view.aim_valid and g.view.aim_mark.visible,"lift wrist changes forecast")
            print("Aiming ",g.view.pointer," ",g.shot_yaw," ",g.shot_pitch," eta ",g.cpu.arrival-g.clock)
            while g.cpu.arrival-g.clock>.136:await physics_frame
            click()
            swung=true
            await grab("G-swing")
            while g.cpu.arrival-g.clock>.023 and g.phase=="live" and g.airborne_hits==0:await physics_frame
            await grab("G-hit")
        if g.phase=="dead":break
    print("result ",g.outcome," ",g.last_floor," legal ",g.successes)
    check(jumped and swung and g.airborne_hits==1,"manual airborne motion")
    await grab("G-dead")
    tap(KEY_F6)
    check(g.replaying,"replay")
    await grab("G-review")
    for n in 420:
        if not g.replaying or g.replay_time>=g.replay_stroke-.16:break
        await process_frame
    check(g.replaying and g.replay_close,"side replay during wind-up")
    await grab("G-cocked")
    for n in 60:
        if not g.replaying or g.replay_time>=g.replay_stroke-.016:break
        await process_frame
    await grab("G-impact")
    var palm:Vector2=g.screen._world(g.human.model.to_global(g.human.model.joints[8].origin))
    check(Rect2(15,35,1570,760).has_point(palm),"hand visible in replay")
    check(g.replay_label!="挥空","replay remembers the touch")
    tap(KEY_F6)
    tap(KEY_F5)
    await grab("G-wide")
    tap(KEY_ESCAPE)
    await ui("back")
    await grab("G-return")
    check(g.phase=="menu" and g.jersey==9,"menu restored")
    done()
