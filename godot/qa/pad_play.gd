extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script res://qa/pad_play.gd
## The fixture suppresses profile writes. Only synthetic joy events control play.
const DEVICE:=71

func send(ev:InputEvent)->void:
    ev.device=DEVICE
    Input.parse_input_event(ev)
    Input.flush_buffered_events()

func axis(id:JoyAxis,value:float)->void:
    var ev:=InputEventJoypadMotion.new()
    ev.axis=id
    ev.axis_value=value
    send(ev)

func press(id:JoyButton,down:bool)->void:
    var ev:=InputEventJoypadButton.new()
    ev.button_index=id
    ev.pressed=down
    ev.pressure=float(down)
    send(ev)

func hit(id:JoyButton)->void:
    press(id,true)
    press(id,false)

func stage(shirt:int,mode:int,seed_value:int=714238)->void:
    g.show_menu()
    g.choose_shirt(shirt)
    g.current_mode=mode
    g.rng.seed=seed_value
    g.play()
    for i in 6:await process_frame

func touched(kind:String,style:String="")->bool:
    for ev in g.strike_log:
        if ev.id==g.active and ev.move==kind and (style=="" or ev.get("take","")==style):return true
    return false

func sticks()->void:
    await stage(9,1)
    var origin:Vector3=g.human.position
    var yaw:float=g.shot_yaw
    axis(JOY_AXIS_LEFT_X,.065)
    axis(JOY_AXIS_RIGHT_X,-.065)
    for i in 6:await process_frame
    check(g.manual_dir.is_zero_approx() and is_equal_approx(g.shot_yaw,yaw),"no drift inside deadzone")
    axis(JOY_AXIS_LEFT_X,.6)
    axis(JOY_AXIS_RIGHT_X,.8)
    for i in 10:await process_frame
    check(g.pad.active and g.manual_dir.x>.03 and g.manual_dir.x<.97 and g.human.position.x>origin.x,"analog step right")
    check(g.shot_yaw<yaw-.01,"right stick turns camera")
    axis(JOY_AXIS_RIGHT_X,0.)
    axis(JOY_AXIS_LEFT_X,1.)
    axis(JOY_AXIS_LEFT_Y,-1.)
    axis(JOY_AXIS_TRIGGER_LEFT,.95)
    for i in 4:await process_frame
    check(g.human.sprinting and g.manual_dir.x>0. and g.manual_dir.z<0. and g.manual_dir.length()<=1.001,"LT sprint and capped diagonal")
    var second:=InputEventJoypadButton.new()
    second.device=DEVICE+1
    second.button_index=JOY_BUTTON_RIGHT_STICK
    second.pressed=true
    Input.parse_input_event(second)
    Input.flush_buffered_events()
    check(g.pad.device==DEVICE and not g.third_person,"second pad cannot interrupt a run")
    axis(JOY_AXIS_LEFT_X,0.)
    axis(JOY_AXIS_LEFT_Y,0.)
    axis(JOY_AXIS_TRIGGER_LEFT,0.)
    for i in 4:await process_frame
    check(g.manual_dir.is_zero_approx() and not g.human.sprinting,"release movement and sprint")
    for down in [false,true,false]:
        second.pressed=down
        Input.parse_input_event(second.duplicate())
        Input.flush_buffered_events()
    check(g.pad.device==DEVICE+1 and g.third_person,"another controller can take over when idle")
    hit(JOY_BUTTON_RIGHT_STICK)
    check(g.pad.device==DEVICE and not g.third_person,"original controller can take over again")
    hit(JOY_BUTTON_RIGHT_STICK)
    check(g.third_person,"RS toggles view")
    hit(JOY_BUTTON_DPAD_UP)
    check(g.assist.normal,"D-pad up selects automatic footwork")
    hit(JOY_BUTTON_DPAD_UP)
    check(not g.assist.enabled and not g.assist.normal,"D-pad up selects manual")
    hit(JOY_BUTTON_DPAD_UP)
    check(g.assist.enabled,"D-pad up toggles assistance on")
    hit(JOY_BUTTON_START)
    var before:float=g.clock
    for i in 8:await process_frame
    check(g.paused_play and g.clock==before,"Start pauses simulation")
    hit(JOY_BUTTON_START)
    for i in 3:await process_frame
    check(not g.paused_play and g.clock>before,"Start resumes simulation")

func serve()->void:
    await stage(7,0)
    check(g.serving(),"7 opens on serve")
    press(JOY_BUTTON_A,true)
    for i in 80:
        await physics_frame
        if g.charge>.58:break
    check(g.holding and g.phase=="toss" and g.charge>.58 and g.charge<.7,"A holds a real toss")
    var level:float=g.charge
    press(JOY_BUTTON_A,false)
    for i in 6:await physics_frame
    check(not g.holding and is_equal_approx(level,g.charge),"release locks serve power")
    for i in 130:
        await physics_frame
        if touched("serve"):break
    check(touched("serve"),"player made service contact")

func smash_and_block()->void:
    await stage(9,1,23071)
    axis(JOY_AXIS_TRIGGER_RIGHT,.06)
    for i in 6:await process_frame
    check(g.phase=="ready" and g.assist.run_style=="","resting trigger does not call for a set")
    axis(JOY_AXIS_TRIGGER_RIGHT,.91)
    for i in 4:await process_frame
    axis(JOY_AXIS_TRIGGER_RIGHT,0.)
    for i in 720:
        await physics_frame
        if g.phase=="dead":break
    await physics_frame
    check(g.phase=="dead" and g.airborne_hits==1 and touched("spike","power"),"RT requests a real power spike")
    var total:int=g.airborne_hits
    hit(JOY_BUTTON_BACK)
    for i in 8:await process_frame
    check(g.replaying and g.replay_time>0.,"Back plays rally")
    hit(JOY_BUTTON_BACK)
    check(not g.replaying and g.airborne_hits==total,"Back exits without counting contacts again")
    await stage(3,4)
    hit(JOY_BUTTON_Y)
    check(g.phase=="live" and g.assist.block_queued,"Y requests cover")
    for i in 328:
        await physics_frame
        if g.phase=="dead":break
    await physics_frame
    check(g.block_touches==1 and touched("block"),"Y leads to legal block contact")

func skills()->void:
    for choice in [[JOY_BUTTON_RIGHT_SHOULDER,"spike","cut"],[JOY_BUTTON_B,"tip",""]]:
        await stage(9,1,23071)
        hit(choice[0])
        for i in 500:
            await physics_frame
            if g.phase=="dead":break
        check(g.airborne_hits==1 and touched(choice[1],choice[2]),"alternate shot "+str(choice))
    await stage(9,0)
    hit(JOY_BUTTON_LEFT_STICK)
    check(g.pass_call,"press left stick to call")
    hit(JOY_BUTTON_DPAD_DOWN)
    check(not g.follow_ball,"down toggles camera tracking")
    hit(JOY_BUTTON_DPAD_DOWN)
    await stage(9,1)
    hit(JOY_BUTTON_DPAD_UP)
    hit(JOY_BUTTON_A)
    hit(JOY_BUTTON_X)
    check(g.human.action=="dive","X performs a manual dive")
    hit(JOY_BUTTON_DPAD_UP)

func lessons()->void:
    g.show_menu()
    g.choose_shirt(9)
    var t=g.tutorial
    t.start(g,2)
    press(JOY_BUTTON_A,true)
    for i in 180:
        await physics_frame
        if t.frozen:break
    check(t.hold=="serve" and t.primary_down,"tutorial recognises a held A")
    press(JOY_BUTTON_A,false)
    check(not t.frozen and not t.primary_down and not g.holding and t.acted,"release A unlocks tutorial serve")
    t.start(g,3)
    press(JOY_BUTTON_A,true)
    for i in 600:
        await physics_frame
        if t.uses_cursor():break
    press(JOY_BUTTON_A,false)
    check(t.state=="good" and touched("dig"),"held A passes receive lesson")
    if t.state!="good":return
    for i in 4:await process_frame
    hit(JOY_BUTTON_A)
    for i in 4:await process_frame
    check(t.index==4 and t.state=="ready","A advances without also starting next lesson")
    hit(JOY_BUTTON_A)
    for i in 300:
        await physics_frame
        if t.frozen:break
    check(t.hold=="set","lesson waits for set")
    hit(JOY_BUTTON_B)
    for i in 300:
        await physics_frame
        if t.uses_cursor():break
    check(t.state=="good" and touched("set"),"B sets the ball")
    t.start(g,5)
    hit(JOY_BUTTON_A)
    for i in 300:
        await physics_frame
        if t.frozen:break
    check(t.hold=="jump","lesson awaits jump")
    hit(JOY_BUTTON_LEFT_SHOULDER)
    for i in 180:
        await physics_frame
        if t.frozen:break
    check(t.hold=="hit" and t.jumped,"LB jumps in the lesson")
    var yaw:float=g.shot_yaw
    axis(JOY_AXIS_RIGHT_X,.68)
    for i in 10:await process_frame
    axis(JOY_AXIS_RIGHT_X,0.)
    check(t.aimed and t.hold=="hit" and g.shot_yaw<yaw,"right stick aims during frozen lesson")
    hit(JOY_BUTTON_BACK)
    check(t.index==5 and t.state=="ready" and not t.frozen,"Back retries lesson")
    hit(JOY_BUTTON_Y)
    check(t.index==6 and not t.medals.has(5),"Y skips without awarding completion")

func run()->void:
    await setup()
    await sticks()
    await serve()
    await smash_and_block()
    await skills()
    await lessons()
    await finish_fixture()
