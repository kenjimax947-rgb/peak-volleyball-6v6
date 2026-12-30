extends "res://qa/fixture.gd"
## State and input boundaries that are independent of the attacker's aim.
func run()->void:
    await setup()
    g.menu_action("shirt3")
    g.menu_action("mode4")
    g.rng.seed=714238
    tap(KEY_ENTER)
    await physics_frame
    tap(KEY_R)
    check(g.phase=="live" and g.assist.block_queued,"R feeds and starts the cover")
    for i in 328:
        await physics_frame
        if g.phase=="dead":break
    await physics_frame
    check(g.block_touches==1 and g.block_points==1,"legal block training contact")
    g.show_menu()
    g.menu_action("mode0")
    tap(KEY_ENTER)
    await physics_frame
    check(g.human.zone in [2,3,4],"front row")
    g.phase="live"
    g.cpu.wall=[g.active,3]
    g.cpu.assignments={g.active:Vector3(.55,0,.35),3:Vector3(-.18,0,.32)}
    g.cpu.predicted=Vector3(.08,3.04,-.56)
    g.cpu.wall_at=g.clock+.91
    var original:Dictionary=g.cpu.assignments.duplicate()
    tap(KEY_SPACE)
    check(g.human.prep>=0. and not g.human.blocking,"ordinary jump")
    tap(KEY_R)
    check(g.cpu.assignments==original and not g.assist.block_queued,"no reassignment during takeoff")
    for k in 12:await physics_frame
    check(g.human.airborne,"in flight")
    tap(KEY_R)
    check(g.cpu.assignments==original and not g.assist.block_queued,"no reassignment in flight")
    g.show_menu()
    g.menu_action("mode4")
    g.menu_action("assist2")
    tap(KEY_ENTER)
    await physics_frame
    click()
    await physics_frame
    tap(KEY_R)
    check(not g.assist.enabled and g.human.blocking and not g.assist.block_queued,"manual R starts jump immediately")
    g.show_menu()
    train_to(3,2,160)
    for high in [false,true]:
        g.begin(3,"match")
        g.phase="live"
        g.cpu.duty="spike"
        g.cpu.receiver=8
        g.cpu.wall=[1,3]
        g.cpu.predicted=Vector3(.05,6.2 if high else 2.93,-.56)
        tap(KEY_R)
        check(g.human.blocking and g.human.uid not in g.cpu.wall,"third player chooses to block")
        check(g.human.jump_power>3.25 if high else g.human.jump_power<1.1,"manual unassigned blocker reads the height")
    done()
