extends "res://qa/play.gd"
## Capture the actual training flow and a live side view, driven by key events.
## The small indicator is part of this recording only, not the game HUD.
var indication:Label
func frames(n:int)->void:
    for _i in n:await process_frame

func add_indicator()->void:
    var layer:=CanvasLayer.new()
    layer.layer=8
    root.add_child(layer)
    indication=Label.new()
    layer.add_child(indication)
    indication.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    indication.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    indication.mouse_filter=Control.MOUSE_FILTER_IGNORE
    indication.add_theme_font_override("font",g.screen.bold)
    indication.add_theme_font_size_override("font_size",24)
    indication.add_theme_color_override("font_color",Color("f7fbff"))
    var background:=StyleBoxFlat.new()
    background.bg_color=Color("061c35ed")
    background.set_corner_radius_all(10)
    background.set_border_width_all(2)
    background.border_color=Color("4debf1")
    indication.add_theme_stylebox_override("normal",background)
    indication.position=Vector2(606,36)
    indication.size=Vector2(388,58)
    indication.hide()

func display(s:String)->void:
    indication.visible=not s.is_empty()
    indication.text=s

func run()->void:
    await setup()
    add_indicator()
    await frames(56)
    display("F3    接球教学")
    tap(KEY_F3)
    await frames(83)
    display("按住鼠标左键")
    button(true)
    for _i in 640:
        await physics_frame
        if g.tutorial.uses_cursor():break
    button(false)
    display("")
    check(g.tutorial.state=="good","left held to pass")
    print("Pass ",g.tutorial.instruction)
    await frames(93)
    tap(KEY_ESCAPE)
    await ui("back")
    await frames(26)
    tap(KEY_F4)
    display("F4    跑位扣球")
    await frames(111)
    display("W  +  A    向左前方助跑")
    key(KEY_W,true)
    key(KEY_A,true)
    for _i in 170:
        await physics_frame
        if Air.horizontal(g.human.position-g.approach_target()).length()<.44:break
    key(KEY_W,false)
    key(KEY_A,false)
    display("松开方向键，站稳")
    await frames(72)
    check(Air.horizontal(g.human.position-g.approach_target()).length()<.26,"ran to left wing")
    display("按住鼠标左键")
    button(true)
    for _i in 660:
        await physics_frame
        if g.focus and g.cpu.arrival-g.clock>.163:
            display("保持按住，鼠标微调")
            aim(lerpf(g.shot_yaw,-.38,.078),lerpf(g.shot_pitch,-.147,.078))
        if g.airborne_hits>0:display("")
        if g.tutorial.uses_cursor():break
    button(false)
    display("")
    check(g.tutorial.state=="good","left wing successful")
    print("Attack ",g.tutorial.instruction," ",g.last_floor)
    await frames(87)
    tap(KEY_ENTER)
    await frames(53)
    await ui("lesson_free")
    tap(KEY_F5)
    display("F5    全场视角")
    await frames(72)
    for i in 2:
        var goal:Vector3=g.approach_target()
        check(goal.is_finite(),"ready on court")
        display("看蓝圈，跑向"+g.approach_name())
        for _i in 260:
            await physics_frame
            var to:=Air.horizontal(goal-g.human.position)
            if to.length()<.86:break
            walk(to)
        button(true)
        display("方向键跑位  +  按住左键")
        var last_hits:int=g.airborne_hits
        for _i in 530:
            await physics_frame
            var to:=Air.horizontal(goal-g.human.position)
            if to.length()>.34 and not g.human.airborne and g.human.prep<0.:walk(to)
            else:
                for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT]:key(k,false)
                display("保持按住左键" if g.airborne_hits==last_hits else "")
            if g.phase=="dead":break
        button(false)
        display("")
        print("Shot ",i+1," planned ",goal," actual ",g.human.takeoff," floor ",g.last_floor," ",g.outcome)
        check(g.success_this_point,"free attack "+str(i))
        if i==0:
            for _i in 300:
                await physics_frame
                if g.phase=="ready":break
            await frames(33)
    await frames(68)
    done()
