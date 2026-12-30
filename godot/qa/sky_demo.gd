extends "res://qa/set_demo.gd"
## Record real moves and compare independently funded training samples. A
## recording-only banner distinguishes the different test skill levels.
var example:Label
var high_test:=240

func setup_banner()->void:
    if "movie" not in flags:return
    var layer:=CanvasLayer.new()
    layer.layer=80
    root.add_child(layer)
    example=Label.new()
    layer.add_child(example)
    example.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    example.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    example.mouse_filter=Control.MOUSE_FILTER_IGNORE
    example.add_theme_font_override("font",g.screen.bold)
    example.add_theme_font_size_override("font_size",23)
    example.add_theme_color_override("font_color",Color("e8faff"))
    var box:=StyleBoxFlat.new()
    box.set_corner_radius_all(7)
    box.border_width_left=5
    box.border_color=Color("51ecdf")
    box.bg_color=Color("071932fa")
    example.add_theme_stylebox_override("normal",box)
    example.hide()

func caption(text:String,in_menu:bool=false)->void:
    if not example:return
    example.text=text
    example.position=Vector2(825,11) if in_menu else Vector2(42,622)
    example.size=Vector2(446,71) if in_menu else Vector2(366,54)
    example.visible=text!=""

func load_example(level:int)->void:
    # Train in this isolated test scene, then spend the last point using
    # the actual keyboard command. Normal saves and rewards never change.
    train_to(9,2,level-1)
    if g.growth.available(9)==0:g.growth.award(9,"match",false,0)
    caption("切换测试档    /    9 号弹跳 %d 级"%(level-1),true)
    marker("SAMPLE "+str(level))
    await pause_for(79)
    tap(KEY_ENTER)
    check(g.growth.level(9,2)==level,"one step in high-rank save")
    caption("测试档  /  %d → %d 级  ·  1 点"%[level-1,level],true)
    await pause_for(74)
    await snap("sky-rank-"+str(level))

func pause_for(n:int)->void:
    for i in (n if "movie" in flags else 8):await process_frame

func menu()->void:
    tap(KEY_ESCAPE)
    g.menu_action("back")
    await pause_for(5)
    check(g.phase=="menu","leave practice")

func play_set(tag:String,route:int)->void:
    if tag=="quick":caption("3 号副攻    /    弹跳 0 级")
    else:caption("9 号主攻    /    弹跳 %d 级"%g.growth.level(9,2))
    tap(KEY_0+route)
    await pause_for(31)
    marker(tag+" READY")
    await snap("sky-"+tag+"-ready")
    await pause_for(32)
    click(MOUSE_BUTTON_RIGHT)
    var high:=-1.
    var top:=-1.
    var shown:=false
    var unfitted:=0
    var pos:=Vector2.ZERO
    for tick in 1000:
        await physics_frame
        if g.phase=="dead":break
        if g.tactics.flying(g):
            if g.ball.position.y>high:high=g.ball.position.y
            if high>6. and g.ball.linear_velocity.y<.15 and not shown:
                shown=true
                snap.call_deferred("sky-"+tag+"-zenith")
            var cam:Camera3D=g.view.camera
            var local:Vector2=cam.unproject_position(g.ball.position)
            if top<.0 or local.y<top:
                top=local.y
                pos=local
            if local.y<.0 and DisplayServer.get_name()!="headless":unfitted+=1
            if g.cpu.arrival-g.clock<.132:snap.call_deferred("sky-"+tag+"-swing")
    marker(tag+" POINT")
    print("Play ",tag," runner ",g.tactics.hitter," height ",g.tactics.actual_height," t ",g.tactics.actual_time," ",g.outcome," screen top ",pos," offscreen ",unfitted)
    check(g.tactics.completed and g.phase=="dead","legal team attack "+tag)
    check(unfitted==0,"whole arc framed "+tag)
    if tag=="plus":check(g.tactics.actual_height>6.5,"continued height growth")
    elif tag=="flat" or tag=="high":check(g.tactics.actual_height>5.8,"raised set "+tag)
    else:check(g.tactics.actual_height<3.35,"only trained jersey jumps high")
    await pause_for(22)
    await snap("sky-"+tag+"-point")
    await pause_for(54)

func run()->void:
    await setup()
    setup_banner()
    if "stress" in flags:high_test=1000
    g.menu_action("assist0")
    g.menu_action("shirt12")
    g.menu_action("mode3")
    g.rng.seed=9417
    tap(KEY_ENTER)
    await pause_for(12)
    marker("BEGIN")
    await play_set("normal",1)
    caption("")
    await menu()
    g.menu_action("shirt9")
    tap(KEY_U)
    tap(KEY_S)
    tap(KEY_S)
    marker("LEVELS")
    check(g.upgrading and g.stat_focus==2,"aim jump upgrades")
    caption("新球员    /    每按一次只升一级",true)
    await pause_for(56)
    for i in 3:
        tap(KEY_ENTER)
        check(g.growth.level(9,2)==i+1 and g.growth.available(9)==2-i,"only one rank per press")
        await pause_for(31)
    await snap("sky-ranks")
    await pause_for(44)
    await load_example(160)
    caption("")
    tap(KEY_ESCAPE)
    g.menu_action("shirt12")
    g.rng.seed=9417
    tap(KEY_ENTER)
    marker("SETTER")
    await play_set("flat",1)
    for i in 300:
        if g.phase=="ready":break
        await physics_frame
    await play_set("quick",2)
    for i in 300:
        if g.phase=="ready":break
        await physics_frame
    await play_set("high",4)
    caption("")
    await menu()
    g.menu_action("shirt9")
    tap(KEY_U)
    check(g.upgrading and g.stat_focus==2,"resume jump upgrades")
    await load_example(high_test)
    caption("")
    tap(KEY_ESCAPE)
    g.menu_action("shirt12")
    g.rng.seed=9417
    tap(KEY_ENTER)
    await play_set("plus",1)
    caption("")
    await menu()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.rng.seed=9417
    tap(KEY_ENTER)
    await pause_for(12)
    marker("SOLO")
    tap(KEY_E)
    for i in 950:
        await physics_frame
        if g.phase=="dead":break
        if g.human.airborne and g.cpu.arrival-g.clock<.13 and not g.human.contact_used:snap.call_deferred("sky-aim")
    marker("SPIKE")
    print("Spike: ",g.top_contact," ",g.outcome," km/h ",g.top_spike)
    check(g.human.jump_level==high_test and g.top_contact>6.5,"first person spike")
    check(g.spike_meter.lift>4.5 and g.spike_meter.height_m==g.top_contact,"measured lift and contact on spike meter")
    await pause_for(21)
    await snap("sky-impact")
    await pause_for(47)
    tap(KEY_F6)
    marker("REPLAY")
    check(g.replaying,"replay high jump")
    for i in 1400:
        await physics_frame
        if not g.replaying:break
        if g.replay_close and g.replay_time>g.replay_impact-.07:snap.call_deferred("sky-replay")
    marker("END")
    check(not g.replaying,"replay ends")
    done()
