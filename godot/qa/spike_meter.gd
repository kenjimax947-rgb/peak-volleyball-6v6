extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script qa/spike_meter.gd
## One retail attack, followed by controlled impacts through the event queue.
func measure(v:Vector3,vin:Vector3)->void:
    var m=g.spike_meter
    check(m.is_active(),"meter appeared")
    check(absf(m.speed_kmh-v.length()*3.6)<.001,"speed from outgoing velocity")
    check(absf(m.force_n-.270*(v-vin).length()/.010)<.01,"vector impulse / 10 ms")

func touch(id:int,move:String,v:Vector3,vin:Vector3)->void:
    g.emit_event("touch",{"id":id,"move":move,"at":g.ball.position,"v":v,
        "incoming":vin,"q":.85,"take":"spike","timing":""})
    g._consume()

func check_shake(m)->void:
    # Hold exit speed constant. Only the change in momentum can vary the kick.
    var out:=Vector3.FORWARD*25.
    var previous:=.0
    for n in [500.,650.,700.,780.,900.,1300.]:
        m.record(out-Vector3.FORWARD*(n/27.),out,"扣球",3.12)
        var peak:=.0
        var tail:=.0
        for i in 40:
            var d:Vector2=m.shake_offset()
            check(d.is_finite() and d==m.shake_offset(),"stable offset while clock is paused")
            peak=maxf(peak,d.length())
            if i>=24:tail=maxf(tail,d.length())
            m.advance(1./120.)
        if n<=650.:check(peak==0.,"no shake on softer shots")
        elif n<=900.:check(peak>previous and tail<.3*peak,"stronger kick with fast decay")
        else:check(is_equal_approx(peak,previous),"maximum amplitude limited")
        check(m.shake_offset()==Vector2.ZERO,"settled after 0.3 s")
        print(n," N, peak offset ",snappedf(peak,.01)," px")
        previous=peak
    m.record(Vector3.BACK*8.,out,"扣球",3.23)
    check(m.shake_offset()!=Vector2.ZERO and is_equal_approx(m.height_m,3.23),"next impact restarts")

func run()->void:
    await setup()
    var m=g.spike_meter
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("feed0")
    g.rng.seed=23071
    tap(KEY_ENTER)
    for i in 49:await physics_frame
    check(not m.is_active() and g.phase=="ready","fresh rally")
    tap(KEY_E)
    var hit:=false
    var height:=.0
    for i in 880:
        await physics_frame
        if g.last_touch==g.active and g.last_kind=="spike":
            hit=true
            var ev:Dictionary=g.strike_log[-1]
            measure(ev.v,ev.incoming)
            height=ev.at.y
            check(height>1. and is_equal_approx(m.height_m,height),"height from contact event")
            print("Live strike ",m.speed_kmh," km/h, ",m.force_n," N, ",height," m")
            break
        if g.phase=="dead":break
        if m.is_active():
            check(false,"premature popup")
            break
    check(hit,"actual spike contact")
    if not hit:
        done()
        return
    for i in 24:await process_frame
    check(g.phase=="dead" and is_equal_approx(m.height_m,height),"height stays fixed after landing")
    g.pause_now()
    var at_pause:float=m.elapsed
    for i in 16:await process_frame
    check(is_equal_approx(m.elapsed,at_pause),"pause freezes lifetime")
    g.resume()
    for i in 68:await process_frame
    check(m.is_active(),"visible after landing")
    for i in 12:await process_frame
    check(not m.is_active() and g.phase=="dead","fades before next rally")
    g.audio.set_enabled(false)
    g.audio.set_enabled(true)
    g.start_replay()
    check(g.replaying,"shot replay opened")
    var duplicate:=false
    for i in 520:
        await process_frame
        if not g.replaying:break
        if m.is_active():duplicate=true
        for voice in g.audio._voices:
            if voice.playing and voice.stream in g.Sound._meter_tones:duplicate=true
    check(not g.replaying and not duplicate,"no duplicate meter or tone during replay")
    var vin:=Vector3(4.,-5.,2.)
    for move in ["tip","block","serve","set","dig","body"]:
        touch(g.active,move,Vector3.FORWARD*22.,vin)
        check(not m.is_active(),"ignore "+move)
    touch(6,"spike",Vector3.BACK*30.,vin)
    check(not m.is_active(),"ignore opponent")
    var level:=-1.
    var brightness:=1.
    for speed in [10.,22.,32.]:
        var v:Vector3=Vector3.FORWARD*speed
        touch(g.active,"spike",v,vin)
        measure(v,vin)
        check(m.strength>level,"speed increases effect intensity")
        var light:float=m._plate().get_luminance()
        check(light<brightness,"higher speed darkens the plate")
        brightness=light
        check(is_zero_approx(m.elapsed),"new contact restarts lifetime")
        level=m.strength
        await process_frame
    check_shake(m)
    g.show_menu()
    check(is_zero_approx(m.height_m) and m.shake_offset()==Vector2.ZERO,"reset height and shake")
    check(not m.is_active(),"no stale meter on return")
    done()
