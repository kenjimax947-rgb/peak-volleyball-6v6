extends "res://qa/highlights.gd"
## Begin on the live roster. Rotate the shirt with the same drag that a
## player would use, then go through the ordinary five-ball input sequence.
func setup()->void:
    await super.setup()
    if DisplayServer.get_name()=="headless":return
    g.menu_action("shirt9")
    g.menu_action("mode0")
    for i in 46:await process_frame
    await grab("ZAFU-lobby")
    var origin:Vector2=g.screen.origin+Vector2(1100.,367.)*g.screen.unit
    button(true,MOUSE_BUTTON_LEFT,origin)
    check(g.preview_drag,"drag on live roster")
    var target:=PI+.326
    for k in 51:
        var t:=smoothstep(0.,51.,float(k+1))
        motion((target*t-g.portrait_yaw)/.0095,0.)
        await process_frame
    check(absf(g.portrait_yaw-target)<.02,"rear of shirt")
    await grab("ZAFU-back")
    for i in 40:await process_frame
    for k in 45:
        var t:=smoothstep(0.,45.,float(k+1))
        motion((lerpf(target,TAU,t)-g.portrait_yaw)/.0095,0.)
        await process_frame
    button(false,MOUSE_BUTTON_LEFT,origin)
    await ui("mode1")
    for i in 24:await process_frame
    print("ON COURT ",Engine.get_frames_drawn())
