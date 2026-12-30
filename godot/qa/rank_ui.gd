extends "res://qa/pad_ui.gd"
## Rendered keyboard, mouse and controller checks for the all-access build.
const Ledger=preload("res://growth.gd")

func snapshot(tag:String)->void:
    for i in 19:await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    var dest:=ProjectSettings.globalize_path("res://../../").simplify_path().trim_suffix("/")
    if dest.get_file()!=".volley-tools":dest=ProjectSettings.globalize_path("user://")
    var filename:=dest.path_join("rank26ui-%d-%s.png"%[img.get_width(),tag])
    check(img.save_png(filename)==OK,"write "+filename)
    print("Saved ",filename)

func run()->void:
    if DisplayServer.get_name()=="headless":
        g.free()
        quit(2)
        return
    g.growth=Ledger.new(false,true)
    await setup()
    g.menu_action("shirt9")
    motion(14.,0.)
    await snapshot("lobby")
    tap(KEY_U)
    check(g.upgrading,"go to upgrade")
    await snapshot("levels")
    await ui("add_2")
    check(g.growth.level(9,2)==100000,"six-digit stat")
    await ui("sub_2")
    check(g.growth.level(9,2)==99999,"refund")
    tap(KEY_ESCAPE)
    tap(KEY_L)
    tap(KEY_END)
    check(g.pause_panel=="tour" and g.tour.cursor==118,"last selected")
    await snapshot("last")
    await ui("tour_pick")
    check(g.tour.stage==118 and g.pause_panel=="","click final")
    tap(KEY_L)
    tap(KEY_HOME)
    hit(JOY_BUTTON_DPAD_RIGHT)
    hit(JOY_BUTTON_A)
    check(g.tour.stage==8 and g.pause_panel=="","gamepad confirms stage nine")
    tap(KEY_L)
    tap(KEY_END)
    tap(KEY_ENTER)
    tap(KEY_ENTER)
    check(g.phase=="ready" and g.cpu.tour_rank==2.,"play final")
    check(g.human.jump_level==99999,"player training reaches match")
    await snapshot("court")
    g.score=[4,0]
    g.phase="live"
    g.point(0,"扣球得分")
    for frame in 380:
        if g.phase=="end":break
        await physics_frame
    check(g.phase=="end" and g.tour.cleared==1 and g.tour.passed(118) and not g.tour.passed(0),"separate clearance")
    await snapshot("result")
    g.show_menu()
    tap(KEY_L)
    await snapshot("saved")
    await finish_fixture()
