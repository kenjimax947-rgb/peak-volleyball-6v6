extends "res://qa/pad_ui.gd"
## Rendered run with --fixed-fps 60 --script qa/sky_ui.gd -- images
## In headless mode the pad gets a synthetic hitbox for its initial focus.
func shifted(code:Key)->void:
    for down in [true,false]:
        var event:=InputEventKey.new()
        event.keycode=code
        event.physical_keycode=code
        event.shift_pressed=true
        event.pressed=down
        Input.parse_input_event(event)
        Input.flush_buffered_events()

func run()->void:
    await setup()
    var images:bool="images" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
    var prefix:="growth-"+str(root.size.x)+"-"
    tap(KEY_U)
    check(g.upgrading and g.jersey==9 and g.growth.available(9)==3,"training starts with three points")
    tap(KEY_D)
    tap(KEY_W)
    check(g.stat_focus==7 and g.jersey==9,"WASD crosses columns and wraps in place")
    tap(KEY_ENTER)
    check(g.growth.level(9,7)==1,"keyboard allocates final stat")
    tap(KEY_MINUS)
    tap(KEY_A)
    tap(KEY_W)
    check(g.stat_focus==2 and g.jersey==9,"keyboard returns to jump")
    if images:await grab(prefix+"open")
    shifted(KEY_ENTER)
    check(g.growth.level(9,2)==1,"Shift Enter adds exactly one")
    tap(KEY_ENTER)
    shifted(KEY_MINUS)
    check(g.growth.level(9,2)==1,"Shift minus refunds exactly one")
    tap(KEY_MINUS)
    check(g.growth.available(9)==3,"initial budget restored")
    for j in 4:check(g.growth.award(9,"match",true,0)==2,"two points per win")
    if images:
        for i in 8:
            await ui("add_"+str(i))
            check(g.growth.level(9,i)==1,"mouse buys skill "+str(i))
        await grab(prefix+"all")
        for i in 8:await ui("sub_"+str(i))
        check(g.growth.available(9)==11,"mouse refunded all")
        await ui("add_2")
        hit(JOY_BUTTON_RIGHT_SHOULDER)
        hit(JOY_BUTTON_LEFT_SHOULDER)
        await settle()
        await select("add_2")
        check(g.growth.level(9,2)==2,"pad reaches jump")
    else:
        g.pad.menu.page="upgrade"
        g.pad.menu.focus="add_2"
        g.screen.hitboxes["add_2"]=Rect2(0,0,61,47)
    var before:int=g.growth.level(9,2)
    press(JOY_BUTTON_A,true)
    for f in 80:await process_frame
    press(JOY_BUTTON_A,false)
    check(g.growth.level(9,2)==before+1,"holding pad A only buys once")
    if images:
        await select("sub_2")
        await select("add_7")
        await select("sub_7")
        await select("add_2")
    hit(JOY_BUTTON_RIGHT_SHOULDER)
    check(g.jersey==3 and g.growth.available(3)==3,"shirt switch preserves independent budget")
    for j in 1000:g.growth.award(3,"match",true,0)
    for target in [20,160,1000]:
        for j in range(g.growth.level(3,2),target):
            check(g.growth.adjust(3,2,1),"valid single increment")
        g.menu_action("add_2")
        check(g.growth.level(3,2)==target+1 and g.growth.spent(3)==target+1,"growth continues above "+str(target))
        if images and target==20:await grab(prefix+"jump")
    if images:
        await settle()
        paths()
        await grab(prefix+"unlimited")
        await select("add_2")
        check(g.growth.level(3,2)==1002,"pad can still buy at four digits")
    hit(JOY_BUTTON_B)
    check(not g.upgrading and g.phase=="menu","back to lobby")
    done()
