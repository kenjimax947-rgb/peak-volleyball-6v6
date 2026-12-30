extends "res://qa/fixture.gd"
## Run only with an isolated APPDATA under .volley-tools/local-impact.
func run()->void:
    var dir:=OS.get_user_data_dir().replace("\\","/").to_lower()
    if not "/.volley-tools/local-impact/" in dir:
        print("Refusing to write outside the temporary test profile")
        g.free()
        quit(2)
        return
    await setup()
    var original:="user://volleyball.cfg"
    var previous:=" " if not FileAccess.file_exists(original) else FileAccess.get_sha256(original)
    g.test_run=false
    g.bindings.pending="power"
    g.bindings.capture(KEY_Z)
    g.menu_action("shirt18")
    g.menu_action("length11")
    g.menu_action("feed2")
    g.menu_action("defense")
    g.menu_action("look")
    g.test_run=true
    var restored=Game.new()
    restored._restore()
    check(restored.bindings.codes.power==KEY_Z,"customized power key survives reload")
    check(previous==(" " if not FileAccess.file_exists(original) else FileAccess.get_sha256(original)),"other edition remains unmodified")
    check(restored.jersey==18 and restored.match_length==11 and restored.tour.stage==0 and restored.feed_style==2 and restored.training_defense and not restored.follow_ball,"settings must persist without playing")
    restored.free()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("feed0")
    g.menu_action("defense")
    g.menu_action("look")
    tap(KEY_ENTER)
    for i in 265:await physics_frame
    check(g.phase=="ready","manual feed waits for user")
    var before:float=g.view.yaw
    check(absf(before-g.shot_yaw)>.15,"automatic head tracking")
    motion(1.,0.)
    check(absf(g.shot_yaw-before)<.015,"mouse picks up visible gaze")
    click()
    for i in 36:await physics_frame
    var at:Vector3=g.ball.position
    var v:Vector3=g.ball.linear_velocity
    var w:Vector3=g.ball.angular_velocity
    g._focus_left()
    for i in 41:await physics_frame
    check(g.paused_play and g.ball.position.distance_to(at)<.00001,"focus pauses physics")
    tap(KEY_ESCAPE)
    check(not g.paused_play and g.ball.linear_velocity.distance_to(v)<.001 and g.ball.angular_velocity.distance_to(w)<.001,"pause restores spin and momentum")
    for i in 850:
        await physics_frame
        if g.phase=="ready":break
    check(g.phase=="ready" and g.last_rally.size()>6,"replay buffer")
    click()
    for i in 57:await physics_frame
    at=g.ball.position
    v=g.ball.linear_velocity
    w=g.ball.angular_velocity
    var timing:float=g.clock
    var score=g.score.duplicate()
    var count:int=g.attempts
    var pos:Vector3=g.human.position
    button(true)
    check(g.assist.down,"hold before replay")
    tap(KEY_F6)
    button(false)
    check(not g.assist.down,"mouse released in replay")
    for i in 38:await physics_frame
    check(g.replaying and is_equal_approx(g.clock,timing),"replay freezes live session")
    tap(KEY_F6)
    check(not g.replaying and g.ball.position.distance_to(at)<.00002 and g.human.position.distance_to(pos)<.00002,"anchor")
    check(v.distance_to(g.ball.linear_velocity)<.001 and w.distance_to(g.ball.angular_velocity)<.001,"replay restores momentum")
    check(score==g.score and count==g.attempts,"replay cannot award points")
    await physics_frame
    await physics_frame
    check(g.ball.position.distance_to(at+v*(2./120.))<.053,"resumed trajectory")
    key(KEY_J,true)
    check(g.assist.down,"keyboard hold")
    tap(KEY_F6)
    key(KEY_J,false)
    check(g.replaying and not g.assist.down,"keyboard release in replay")
    tap(KEY_F6)
    print("Settings, follow camera, pause, replay and resume")
    done()
