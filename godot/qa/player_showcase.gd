extends "res://qa/power_demo.gd"
## Record with --fixed-fps 60 --write-movie <path>.avi -- fast
## The regular rally and replay follow a short turntable in the lobby.
func tap(k:Key)->void:
    # Only the recorder receives these events. A connected controller can
    # keep driving a different window while this movie is rendered.
    for down in [true,false]:
        var ev:=InputEventKey.new()
        ev.keycode=k
        ev.physical_keycode=k
        ev.pressed=down
        g._input(ev)

func setup()->void:
    root.set_disable_input(true)
    g.test_controls=true
    await super.setup()
    Input.joy_connection_changed.disconnect(g._pad_connection)
    for n in [7,12,3,9]:
        g.menu_action("shirt"+str(n))
        for i in 88:
            g.portrait_yaw=lerpf(-.18,.56,smoothstep(.0,1.,i/87.))
            await process_frame
    g.menu_action("mode1")
    g.menu_action("preview")
    g.stage_time=2.*g.CLIP_TIME
    for i in 204:
        g.portrait_yaw=lerpf(-.43,.56,smoothstep(.0,1.,i/203.))
        await process_frame
    g.menu_action("preview")
    g.portrait_yaw=.0
