extends "res://qa/fixture.gd"
## 16:9, minimum window. Measure what the player sees at 60 Hz, using
## the actual first-person lens and last displayed prediction.
func run()->void:
    await setup()
    root.size=Vector2i(800,450)
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("feed0")
    g.rng.seed=23071
    tap(KEY_ENTER)
    for n in 8:
        for k in 350:
            if g.phase=="ready":break
            await physics_frame
        for k in 15:await physics_frame
        tap(KEY_E)
        var ball_view:=0
        var aim_view:=0
        var frames:=0
        var xs:=[]
        for i in 600:
            await process_frame
            if g.phase=="dead":break
            if not g.human.airborne or g.human.contact_used or not g.focus or not g.view.pointer.is_finite():continue
            var eta:float=g.cpu.arrival-g.clock
            if eta>.26 or eta<.036:continue
            var viewport:Vector2=root.get_visible_rect().size
            var camera:Camera3D=g.view.camera
            var p:Vector2=camera.unproject_position(g.ball.position)/viewport
            var marker:Vector2=camera.unproject_position(g.view.pointer)/viewport
            if frames%4==0:xs.append(Vector3(eta,p.y,marker.y).snapped(Vector3.ONE*.01))
            frames+=1
            if p.y>=.04 and p.y<=.91 and p.x>.04 and p.x<.96:ball_view+=1
            if marker.y>=.06 and marker.y<=.93 and marker.x>.04 and marker.x<.96:aim_view+=1
        print("Sight ",n," ",ball_view," ball + ",aim_view," marker / ",frames," ",xs)
        check(frames>5 and aim_view>=frames*.67 and ball_view>=frames*.67,"ball and reticle in focus "+str(n))
    for i in 330:
        if g.phase=="end":break
        await physics_frame
    check(g.phase=="end" and g.top_spike>100. and g.floor_pins>0,"complete drill")
    if DisplayServer.get_name()!="headless":await grab("blast-result")
    done()
