extends "res://qa/fixture.gd"
## Real menu and input events. Includes an intentionally missed ball.
func next_ball()->void:
    for f in 1700:
        if g.phase in ["ready","end"]:break
        await physics_frame
    check(g.phase=="ready","new ball waits for the player")
    await physics_frame

func finish_ball()->void:
    for f in 1400:
        if g.phase in ["dead","end"]:break
        await physics_frame
    check(g.phase=="dead","rally resolved")

func run()->void:
    await setup()
    var b=g.tactics
    g.menu_action("mode3")
    g.menu_action("shirt12")
    tap(KEY_ENTER)
    for i in 182:await physics_frame
    check(g.phase=="ready" and g.third_person and b.selected==1,"see entire court; wait for practice input")
    tap(KEY_2)
    var old_origin:Vector3=b.origin
    key(KEY_D,true)
    for i in 14:await physics_frame
    key(KEY_D,false)
    for i in 30:await physics_frame
    check(b.origin.x>old_origin.x+.22 and absf(b.origin.x-g.human.position.x)<.125,"preview follows a moving setter")
    key(KEY_A,true)
    for i in 14:await physics_frame
    key(KEY_A,false)
    for i in 30:await physics_frame
    tap(KEY_1)
    click(MOUSE_BUTTON_WHEEL_UP)
    check(b.selected==0 and b.hud(g).path.is_empty(),"wheel reaches auto")
    click(MOUSE_BUTTON_WHEEL_UP)
    check(b.selected==5 and b.target.z>3.,"wheel wraps")
    g.bindings.codes["cut"]=KEY_1
    tap(KEY_1)
    check(b.selected==5 and b.hud(g)["keys"][1]=="","respect custom key")
    g.bindings.reset()
    tap(KEY_1)
    check(b.selected==1,"reset custom binding")
    tap(KEY_ESCAPE)
    click(MOUSE_BUTTON_WHEEL_DOWN)
    tap(KEY_2)
    check(g.paused_play and b.selected==1,"pause ignores playbook input")
    tap(KEY_ESCAPE)
    tap(KEY_F5)
    check(not g.third_person,"switch to first person")
    click(MOUSE_BUTTON_RIGHT)
    for i in 26:await physics_frame
    check(b.incoming(g) and b.hud(g).queued,"RMB queued the real set")
    tap(KEY_3)
    check(b.route==3 and b.target.x>3.,"switch the pin on a live pass")
    for i in 310:
        await physics_frame
        if b.flying(g):break
    check(b.flying(g) and b.used==3,"live call applied before contact")
    var v:Vector3=g.ball.linear_velocity
    var target:Vector3=b.target
    tap(KEY_1)
    click(MOUSE_BUTTON_WHEEL_UP)
    check(v==g.ball.linear_velocity and target==b.target and b.used==3,"no steering after release")
    await finish_ball()
    check(g.success_this_point and b.completed and g.successes==1,"back attack connected")
    await next_ball()
    check(b.selected==3 and b.completed==false,"same play, new attempt")
    tap(KEY_4)
    click(MOUSE_BUTTON_RIGHT)
    for f in 380:
        await physics_frame
        if g.cpu.arrival-g.clock<.093:break
    tap(KEY_3)
    await finish_ball()
    check(b.used==4 and b.selected==3 and b.completed and b.note!="","too late to reach opposite pin, cover with a high set")
    print("Late call -> ",b.used," ",b.note," t=",b.actual_time)
    await next_ball()
    tap(KEY_0)
    click(MOUSE_BUTTON_RIGHT)
    check(g.cpu.support==b._base_support and g.cpu.routes.feet==b._base_feet,"auto restores routes")
    await finish_ball()
    check(b.deliveries==3 and b.used==0,"preserve automatic set")
    await next_ball()
    tap(KEY_H)
    check(g.assist.normal,"H selects normal footwork")
    tap(KEY_2)
    click(MOUSE_BUTTON_RIGHT)
    await finish_ball()
    check(not g.success_this_point and b.deliveries==3,"normal follows pass without auto-setting")
    await next_ball()
    click(MOUSE_BUTTON_RIGHT)
    for f in 320:
        await physics_frame
        if g.cpu.arrival-g.clock<=.127:
            click(MOUSE_BUTTON_RIGHT)
            break
    await finish_ball()
    check(b.deliveries==4 and b.used==2 and b.completed,"normal mode supplies feet, not the release")
    await next_ball()
    tap(KEY_H)
    check(g.assist.style==2,"full manual")
    click(MOUSE_BUTTON_RIGHT)
    await finish_ball()
    check(not g.success_this_point and b.deliveries==4,"manual does not play for the user")
    await next_ball()
    tap(KEY_1)
    click(MOUSE_BUTTON_RIGHT)
    for f in 320:
        await physics_frame
        if not b.incoming(g):break
        var diff:Vector3=g.cpu.stance-g.human.position-g.human.velocity*.06
        key(KEY_A,diff.x<-.07)
        key(KEY_D,diff.x>.07)
        key(KEY_W,diff.z<-.07)
        key(KEY_S,diff.z>.07)
        if g.cpu.arrival-g.clock<.125:
            click(MOUSE_BUTTON_RIGHT)
            break
    for k in [KEY_A,KEY_D,KEY_W,KEY_S]:key(k,false)
    await finish_ball()
    check(b.deliveries==5 and b.used==1 and b.completed,"manual movement and timed release")
    print("Input, manual, fallback, connection counts ",b.deliveries,"/",b.connections,"/",b.points)
    g.show_menu()
    g.menu_action("assist0")
    g.menu_action("set_defense")
    tap(KEY_ENTER)
    await physics_frame
    for i in 3:
        await next_ball()
        tap(KEY_4)
        click(MOUSE_BUTTON_RIGHT)
        for f in 800:
            await physics_frame
            if b.completed or g.phase=="dead":break
        button(true)
        await finish_ball()
        button(false)
        check(g.success_this_point and b.connections==g.successes and b.connections==i+1,"grade survives a blocked return and second input")
    g.show_menu()
    g.menu_action("mode0")
    g.menu_action("shirt9")
    tap(KEY_ENTER)
    tap(KEY_3)
    click(MOUSE_BUTTON_WHEEL_DOWN)
    check(b.selected==0 and b.deliveries==0 and b.hud(g).is_empty() and not g.third_person,"regular match stays first-person and keeps number keys isolated")
    done()
