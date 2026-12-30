extends "res://qa/fixture.gd"
## Run rendered with --disable-vsync. Compare draw load at identical poses,
## not wall-clock FPS from a --fixed-fps recording.
func probe(title:String)->void:
    for _warmup in 7:await RenderingServer.frame_post_draw
    var frames:=[]
    for i in 28:
        var t:=Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        frames.append((Time.get_ticks_usec()-t)/1000.)
    frames.sort()
    var tris:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
    var draws:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
    var hidden:=title in ["Cover","Banner"]
    check(root.disable_3d==hidden,"viewport state "+title)
    if hidden:check(draws==0 and tris==0,"no hidden court geometry "+title)
    else:check(draws>0 and tris>0,"visible 3D "+title)
    print(title," 3D=",not root.disable_3d," draws=",draws," prim=",tris," median=",snapped(frames[14],.01)," p90=",snapped(frames[25],.01))
func run()->void:
    await setup()
    root.size=Vector2i(1280,720)
    await probe("Cover")
    g.menu_action("scout")
    await probe("Banner")
    g.menu_action("scout_back")
    g.menu_action("shirt9")
    await probe("Model")
    g.menu_action("preview")
    await probe("Action")
    g.menu_action("preview")
    g.menu_action("tour")
    await probe("Arena")
    g.menu_action("dismiss")
    g.menu_action("start")
    g.set_physics_process(false)
    await probe("On court")
    tap(KEY_F5)
    await probe("Wide")
    await finish_fixture()
