extends "res://qa/fixture.gd"

func wheel(direction:MouseButton)->void:
    var pt:Vector2=g.screen.origin+Vector2(1040,401)*g.screen.unit
    button(true,direction,pt)
    button(false,direction,pt)
    for i in 4:await RenderingServer.frame_post_draw

func run()->void:
    await setup()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"real30"))
    for i in 10:await RenderingServer.frame_post_draw
    await ui("shirt9")
    await grab("real30/upper")
    await wheel(MOUSE_BUTTON_WHEEL_UP)
    check(g.portrait_focus==1,"portrait")
    await grab("real30/face")
    await ui("shirt17")
    await grab("real30/bench")
    await ui("shirt9")
    await wheel(MOUSE_BUTTON_WHEEL_DOWN)
    await wheel(MOUSE_BUTTON_WHEEL_DOWN)
    check(g.portrait_focus==-1,"kit")
    await grab("real30/kit")
    await wheel(MOUSE_BUTTON_WHEEL_DOWN)
    check(g.portrait_focus==-2,"gear")
    g.portrait_yaw=1.05
    await grab("real30/gear")
    g.portrait_yaw=.0
    tap(KEY_TAB)
    await wheel(MOUSE_BUTTON_WHEEL_UP)
    check(g.preview_action and g.portrait_focus==-2,"action zoom lock")
    tap(KEY_TAB)
    root.size=Vector2i(800,450)
    await grab("real30/small")
    await wheel(MOUSE_BUTTON_WHEEL_UP)
    check(g.portrait_focus==-1,"small viewport")
    root.size=Vector2i(1600,900)
    await ui("start")
    check(g.phase=="ready","match")
    await grab("real30/field")
    await finish_fixture()

