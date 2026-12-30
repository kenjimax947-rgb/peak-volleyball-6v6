extends "res://qa/pad_play.gd"
## Rendered input test. Navigate the exact hitboxes available at each step.
const KEYS=[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]

func settle()->void:
    for i in 3:await RenderingServer.frame_post_draw

func paths()->Dictionary:
    var menu=g.pad.menu
    var paths_to:Dictionary={menu.focus:[]}
    var boxes:Dictionary=g.screen.hitboxes
    if not boxes.has(menu.focus):
        check(false,"no initial focus "+menu.page+" "+menu.focus)
        return paths_to
    var queue:Array=[menu.focus]
    while not queue.is_empty():
        var current:String=queue.pop_front()
        for k in KEYS:
            var next:String=menu.neighbor(boxes,current,g.pad.DIRECTIONS[k])
            if next!="" and not paths_to.has(next):
                paths_to[next]=paths_to[current]+[k]
                queue.append(next)
    for key in boxes:check(paths_to.has(key),"unreachable "+menu.page+" "+key)
    return paths_to

func select(name_id:String)->void:
    await settle()
    var path:=paths()
    if not path.has(name_id):
        check(false,"no path to "+name_id)
        return
    for btn in path[name_id]:hit(btn)
    check(g.pad.menu.focus==name_id,"focus "+name_id+" got "+g.pad.menu.focus)
    if g.pad.menu.focus==name_id:hit(JOY_BUTTON_A)
    await settle()

func run()->void:
    await setup()
    for id in Input.get_connected_joypads():
        print("Joypad ",id," ",Input.get_joy_name(id)," mapped=",Input.is_joy_known(id))
    root.size=Vector2i(1280,720)
    hit(JOY_BUTTON_RIGHT_SHOULDER)
    check(g.pad.active and g.jersey==3,"RB changes player")
    hit(JOY_BUTTON_LEFT_SHOULDER)
    check(g.jersey==9,"LB changes player")
    await settle()
    check(g.pad.menu.focus=="start","default start")
    await select("tour")
    check(g.pause_panel=="tour","pad opens tour")
    hit(JOY_BUTTON_DPAD_DOWN)
    hit(JOY_BUTTON_A)
    check(g.pause_panel=="tour" and g.tour.cursor==1,"pad cannot select locked opponent")
    hit(JOY_BUTTON_Y)
    hit(JOY_BUTTON_A)
    await settle()
    check(g.pause_panel=="" and g.pad.menu.focus=="start","pad returns to challenge")
    await grab("pad16-lobby")
    await select("assist1")
    check(g.assist.normal,"controller selects footwork only")
    await select("assist2")
    check(g.assist.style==2,"controller selects manual")
    await select("assist0")
    check(g.assist.enabled,"controller restores one-button mode")
    for btn in paths()["exit"]:hit(btn)
    check(g.pad.menu.focus=="exit","controller over exit")
    motion(16.,0.)
    check(not g.pad.active and g.pad.menu.focus=="","mouse clears hidden focus")
    hit(JOY_BUTTON_RIGHT_SHOULDER)
    hit(JOY_BUTTON_LEFT_SHOULDER)
    await settle()
    check(g.pad.menu.focus=="start","reactivation restores safe focus")
    axis(JOY_AXIS_LEFT_Y,-.95)
    var moved:String=g.pad.menu.focus
    check(moved!="start","stick navigates")
    axis(JOY_AXIS_LEFT_Y,-.99)
    check(moved==g.pad.menu.focus,"no duplicate stick step")
    axis(JOY_AXIS_LEFT_Y,0.)
    hit(JOY_BUTTON_X)
    check(g.preview_action,"X opens preview")
    hit(JOY_BUTTON_B)
    check(not g.preview_action,"B closes preview")
    hit(JOY_BUTTON_Y)
    await select("add_0")
    check(g.growth.level(9,0)==1,"upgrade")
    await select("sub_0")
    check(g.growth.level(9,0)==0,"refund")
    hit(JOY_BUTTON_B)
    await select("mode2")
    await select("mode4")
    check(g.current_mode==4,"drill select")
    root.size=Vector2i(800,450)
    await select("settings")
    await grab("pad16-settings")
    await select("gamepad")
    await select("pad_sens2")
    await select("pad_zone2")
    await select("pad_vibe")
    check(g.pad.sensitivity==2 and g.pad.deadzone==2 and not g.pad.vibration,"pad settings")
    var config:=ConfigFile.new()
    g.pad.save_into(config)
    var restored=preload("res://gamepad.gd").new()
    restored.restore(config)
    check(restored.sensitivity==2 and restored.deadzone==2 and not restored.vibration,"pad saved preferences")
    await grab("pad16-controls")
    hit(JOY_BUTTON_B)
    await select("bindings")
    await select("bind_block")
    hit(JOY_BUTTON_B)
    check(g.bindings.pending=="" and g.pause_panel=="bindings","cancel binding")
    hit(JOY_BUTTON_B)
    hit(JOY_BUTTON_B)
    hit(JOY_BUTTON_BACK)
    await grab("pad16-help")
    hit(JOY_BUTTON_B)
    await select("mode1")
    tap(KEY_RIGHT)
    check(not g.pad.active and g.jersey==3,"keys retake prompts")
    hit(JOY_BUTTON_LEFT_SHOULDER)
    check(g.pad.active and g.jersey==9,"controller retakes prompts")
    hit(JOY_BUTTON_START)
    await settle()
    check(g.phase=="ready" and g.mode=="spike","Start into practice")
    await grab("pad16-court")
    hit(JOY_BUTTON_START)
    await select("help")
    hit(JOY_BUTTON_B)
    await select("resume")
    check(not g.paused_play,"pad resume")
    press(JOY_BUTTON_A,true)
    axis(JOY_AXIS_LEFT_X,.91)
    axis(JOY_AXIS_TRIGGER_LEFT,1.)
    check(g.assist.down,"hold assist during practice")
    g._pad_connection(DEVICE,false)
    check(not g.pad.active and g.pad.movement()==Vector2.ZERO and not g.pad.sprint and g.paused_play and not g.assist.down,"unplug stops play and releases inputs")
    check(g.pad.unplugged,"disconnect notice")
    await grab("pad16-unplug")
    g._pad_connection(DEVICE,true)
    press(JOY_BUTTON_A,false)
    hit(JOY_BUTTON_START)
    await settle()
    check(g.pad.active and not g.paused_play and not g.assist.down,"resume without stuck input")
    hit(JOY_BUTTON_START)
    await select("back")
    await select("tutorial")
    await grab("pad16-lesson")
    check(g.learning,"pad start lesson")
    for i in 7:hit(JOY_BUTTON_Y)
    await select("lesson_match")
    check(not g.learning and g.mode=="match","pad start after tutorial")
    g.phase="live"
    g.score=[4,0]
    g.point(0,"扣球得分")
    for i in 360:
        if g.phase=="end":break
        await physics_frame
    await settle()
    check(g.phase=="end","match result")
    await select("upgrade")
    check(g.phase=="menu" and g.upgrading,"upgrade from result")
    await finish_fixture()
