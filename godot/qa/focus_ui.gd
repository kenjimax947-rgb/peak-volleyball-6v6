extends "res://qa/pad_ui.gd"
## Rendered test. Uses the menu's own directional focus graph and dispatches
## controller, mouse and key actions through the production scene.
func capture(tag:String)->void:
    await settle()
    if "images" not in OS.get_cmdline_user_args():return
    var dest:=ProjectSettings.globalize_path("user://")
    var project:=ProjectSettings.globalize_path("res://../../").simplify_path().trim_suffix("/")
    if project.get_file()==".volley-tools":dest=project
    var img:=root.get_texture().get_image()
    var filename:=dest.path_join("focus25ui-%d-%s.png"%[img.get_width(),tag])
    check(img.save_png(filename)==OK,"write "+filename)
    print(filename)

func cards()->void:
    var screen=g.screen
    for i in 6:
        var code:="control_"+str(i+1)
        if not screen.hitboxes.has(code):
            check(false,"missing "+code)
            continue
        var box:Rect2=screen.hitboxes[code]
        var center:Vector2=screen.origin+screen.unit*box.get_center()
        check(screen.hit(center)==code,"scaled hit test "+code)
        for other in screen.hitboxes:
            if other!=code:check(not box.intersects(screen.hitboxes[other]),"overlap "+code+" "+other)

func run()->void:
    if DisplayServer.get_name()=="headless":
        print("Run with a display for rendered UI tests")
        quit(2)
        return
    await setup()
    g.set_physics_process(false)
    await stage(9,0)
    motion(9.,0.)
    await capture("game")
    tap(KEY_ESCAPE)
    check(g.paused_play,"pause")
    await capture("pause")
    cards()
    await ui("help")
    await capture("help")
    tap(KEY_ESCAPE)
    await settle()
    var expected:int=g.zone_player(0,3).uid
    await ui("control_3")
    check(g.active==expected and not g.paused_play,"mouse changes active player and resumes")
    await settle()
    hit(JOY_BUTTON_START)
    await capture("pad")
    check(g.paused_play and g.pad.menu.focus=="resume","pad pause focus")
    cards()
    await select("help")
    await capture("pad-help")
    hit(JOY_BUTTON_B)
    await settle()
    expected=g.zone_player(0,2).uid
    await select("control_2")
    check(g.active==expected and not g.paused_play,"pad switch")
    await capture("pad-game")
    tap(KEY_ESCAPE)
    await settle()
    expected=g.zone_player(0,6).uid
    tap(KEY_6)
    check(g.active==expected and not g.paused_play,"number key switch")
    check(g.reward_jersey()==9,"opening player keeps training")
    await capture("after")
    g.score=[5,2]
    g.phase="end"
    g.reward_points=2
    await capture("result")
    await stage(9,1)
    tap(KEY_ESCAPE)
    await settle()
    check(g.paused_play and not g.screen.hitboxes.has("control_1"),"drill pause unchanged")
    done()
