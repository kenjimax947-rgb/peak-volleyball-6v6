extends "res://qa/play.gd"
## Continuous live sequence for --write-movie. One attack key per pass,
## ordinary camera/replay controls. No changes to time, animation or ball.
var capture:=false
var pictures:={}

func instant(name:String)->void:
    if not capture or pictures.has(name):return
    pictures[name]=true
    await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    check(img.save_png(ProjectSettings.globalize_path(OUT+"G13-"+name+".png"))==OK,"snapshot "+name)

func mark(id:int,stage:String)->void:
    print("MARK ",id+1," ",stage," ",Engine.get_frames_drawn()," t ",snapped(g.clock,.001))

func run()->void:
    await setup()
    capture=DisplayServer.get_name()!="headless" and "images" in OS.get_cmdline_user_args()
    if capture:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("feed0")
    g.rng.seed=23071
    tap(KEY_ENTER)
    check(g.sound_on and g.assist.enabled,"default sound and controls")
    var actions:=[KEY_E,KEY_E,KEY_Q,KEY_E,KEY_J]
    for id in actions.size():
        for k in 480:
            if g.phase=="ready":break
            await physics_frame
        check(g.phase=="ready","drill ready")
        if id==1 or id==3:tap(KEY_F5)
        mark(id,"ready")
        for k in 68 if id==0 else 24:await physics_frame
        var was:int=g.airborne_hits
        var started_at:float=g.clock
        var origin:Vector3=g.human.position
        var at:=-1.
        var steered:=false
        if actions[id]==KEY_J:click()
        else:tap(actions[id])
        for k in 740:
            await physics_frame
            if g.phase=="dead":break
            if g.phase=="ready" and g.clock-started_at>.27:instant("run")
            if g.focus and g.cpu.arrival-g.clock<.263 and not steered:
                steered=true
                if id==4:motion(67.,-12.)
                elif id==2:motion(-66.,2.)
                instant("focus"+str(id))
            if g.airborne_hits>was and at<0.:
                at=g.clock
                mark(id,"hit")
                print("   ",g.last_impact," speed ",snapped(g.last_speed,.1)," km/h from ",snapped(origin.distance_to(g.human.takeoff),.01))
                check(Engine.time_scale>.999,"no post-contact slowdown")
                instant("contact"+str(id))
            if at>0. and g.clock-at>.084:instant("speed"+str(id))
            if at>0. and g.clock-at>.184:instant("fall"+str(id))
        mark(id,"floor")
        print("   ",g.outcome," flight ",snapped(g.clock-at,.01),"s landing ",g.last_floor)
        instant("landing"+str(id))
        check(g.airborne_hits==was+1 and g.success_this_point,"clean contact "+str(id))
        if id==3:
            for k in 54:await physics_frame
            tap(KEY_F6)
            mark(id,"replay")
            var captured:=false
            for k in 475:
                await process_frame
                if not g.replaying:break
                if not g.replay_close:continue
                var offset:float=g.replay_time-g.replay_impact
                if offset>-.16:instant("draw")
                if offset>=-.003:
                    if not captured:mark(id,"slow-hit")
                    captured=true
                    instant("side")
                if offset>.119:instant("finish")
            check(not g.replaying and captured,"replay completed with an impact frame")
            mark(id,"resume")
    for k in 108:await physics_frame
    check(g.successes==5,"five complete attacks")
    done()
