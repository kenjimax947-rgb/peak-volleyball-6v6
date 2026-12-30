extends "res://qa/highlights.gd"
## End-to-end live capture. All movement and contacts use the same bindings
## and physics ticks as a player's game. -- fast trims repeats for GPU checks.
var stamp:=0
var fast:=false
var guard:=false

func instant(name:String)->void:
    if not capture or pictures.has(name):return
    pictures[name]=true
    await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    check(img.save_png(ProjectSettings.globalize_path(OUT+"blast-"+name+".png"))==OK,"snapshot "+name)

func clip(title:String)->void:
    print("CLIP ",stamp," ",title," ",Engine.get_frames_drawn()," ",snapped(g.clock,.001))

func watch(prefix:String,block:bool)->void:
    for k in 0 if "early" in OS.get_cmdline_user_args() else 56:await physics_frame
    var stats:=[g.floor_pins,g.block_touches,g.block_points,g.top_spike]
    tap(KEY_F6)
    clip("replay")
    var sampled:=false
    var glow:=false
    var wave:=false
    var streak:=false
    for k in 510:
        await process_frame
        if not g.replaying:break
        for fx in g.impact.bursts.active:
            if fx.ground and g.replay_time-fx.when>.115:
                wave=true
                check(not g.impact._trail.visible,"trail ends on landing")
        if not g.replay_close:continue
        var offset:float=g.replay_time-g.replay_impact
        if offset>.02 and offset<.12 and g.impact._trail.visible:streak=true
        if offset>=-.004 and not sampled:
            clip("slow")
            sampled=true
        if offset>=.037:
            instant(prefix+"-side")
            if not g.impact.bursts.active.is_empty():glow=true
        if offset>=.109:instant(prefix+"-follow")
        if offset>=.242:instant(prefix+"-sidefloor")
        if block:check(g.replay_label=="拦网","block replay framed")
    check(not g.replaying and sampled and glow and wave,"recorded hand and ground impulses")
    check(streak,"recorded flight trail")
    check(stats==[g.floor_pins,g.block_touches,g.block_points,g.top_spike],"no duplicate points on replay")
    clip("resume")

func stage(wall:bool,defense:bool=false)->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt3" if wall else "shirt9")
    g.menu_action("mode4" if wall else "mode1")
    g.menu_action("feed0")
    if g.training_defense!=defense:g.menu_action("defense")
    g.rng.seed=714238 if wall else 23071
    if not fast:
        for i in 40:await process_frame
    tap(KEY_ENTER)
    await physics_frame

func play_ball(prefix:String,wall:bool,review:bool=false,wide:bool=false)->void:
    for k in 375:
        if g.phase=="ready":break
        await physics_frame
    check(g.phase=="ready","ready "+prefix)
    if wide!=g.third_person:tap(KEY_F5)
    clip("ready")
    for k in 48:await physics_frame
    instant(prefix+"-ready")
    tap(KEY_R if wall else KEY_E)
    var shot:=-1.
    var steel:=false
    for k in 880:
        await physics_frame
        if g.phase=="dead":break
        if g.assist.block_queued:instant(prefix+"-step")
        if g.focus and g.cpu.arrival-g.clock<.23:instant(prefix+"-aim")
        if shot<0. and g.last_touch==g.active and g.last_kind in ["spike","block"]:
            shot=g.clock
            clip("hit")
            print("CONTACT ",prefix," ",g.last_impact," ",snapped(g.impact.last_speed,.1))
            check(g.last_impact==("roof" if wall else "hammer"),"correct impact sample")
            check(absf(Engine.time_scale-1.)<.001,"full flight speed")
            instant(prefix+"-contact")
        if shot>=0.:
            if not g.impact.bursts.active.is_empty():steel=true
            if g.clock-shot>.025:instant(prefix+"-burst")
            if g.clock-shot>.071:instant(prefix+"-trail")
    clip("floor")
    await physics_frame
    print("LAND ",prefix," ",g.outcome," ",g.last_floor," ",g.last_floor_cue," t ",snapped(g.clock-shot,.001)," pinned ",g.impact.pinned(g))
    check(g.phase=="dead" and shot>=.0 and steel,"ball played "+prefix)
    if g.last_floor.is_finite():
        check(g.replay_frames.any(func(f):return f.has("ground") and f.ground.cue==g.last_floor_cue),"actual replay landing")
    if g.impact.pinned(g):check(g.floor_pins>0 and g.top_spike>=80.,"pin counter")
    if wall:check(g.block_points>0 and g.block_touches>=g.block_points,"block counter")
    if not guard:
        check(g.last_floor.is_finite() and g.last_floor.z<.0 and g.winner==0,"legal winner")
        if not wall:check(g.last_floor_cue=="slam","hard floor")
        if prefix=="pin":check(g.impact.pinned(g),"inside attack line")
    for k in 0 if "early" in OS.get_cmdline_user_args() else 38:
        await physics_frame
        if k==8:instant(prefix+"-land")
        if k==18:instant(prefix+"-wave")
        if k==35:instant(prefix+"-end")
    if review:await watch(prefix,wall)
    stamp+=1

func run()->void:
    await setup()
    var args:=OS.get_cmdline_user_args()
    fast="fast" in args
    capture=DisplayServer.get_name()!="headless" and "images" in args
    if capture:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
    await stage(false)
    await play_ball("pin",false,true)
    if not fast:await play_ball("opposite",false,false,true)
    await stage(true)
    await play_ball("block",true,true)
    if not fast:
        await play_ball("double",true,false,true)
        guard=true
        await stage(false,true)
        await play_ball("defense",false,false)
    for i in 85:await physics_frame
    clip("end")
    done()
