extends "res://qa/fixture.gd"
## No position tweaks, no player-picking AI. Initiate each defense before
## the server jumps. The first six assisted serves are for short footwork.
func run()->void:
    await setup()
    var args:=OS.get_cmdline_user_args()
    var saved:={}
    var continuous:bool="continuous" in args
    for mode in (["dive"] if "inspect" in args else (["receive"] if "short" in args else ["receive","dive","set"])):
        g.menu_action("mode"+str(g.DRILLS.find(mode)))
        g.menu_action("shirt12" if mode=="set" else "shirt18")
        tap(KEY_ENTER)
        var all:int=0
        var tries:=0
        var near_count:=0
        var held:bool=false
        var current:=-1
        var last_phase:=""
        var far:=0.
        var max_step:=0.
        var pos:Vector3=g.human.position
        var spot:=Vector3.ZERO
        var gap:=.0
        var route:=""
        var repeats:=0
        while g.phase!="end" and repeats<9800:
            await physics_frame
            repeats+=1
            if g.phase=="ready":
                pos=g.human.position
                if current!=g.attempts:
                    current=g.attempts
                    spot=pos
                    gap=0.
                    held=true
                    if not continuous or current==0:button(true)
                    if current%2 and mode=="receive" and not continuous:
                        button(false)
                        held=false
            if g.phase=="live" and g.active==g.cpu.receiver and g.phase!=last_phase:
                gap=Vector3(g.cpu.stance.x-spot.x,0,g.cpu.stance.z-spot.z).length()
            if "inspect" in args and current<2 and g.phase=="live":
                var p=g.human
                var eta:float=g.cpu.arrival-g.clock
                if p.action=="dive" and absf(p.swing)<.144 and repeats%3==0:
                    var best:=999.
                    var idx:=-1
                    for k in 12:
                        if p.joints_now[k].distance_to(g.ball.position)<best:
                            best=p.joints_now[k].distance_to(g.ball.position)
                            idx=k
                    print("tick ",current," dt ",snapped(p.swing,.001)," yaw ",snapped(p.rotation.y,.01)," rel ",(g.ball.position-p.position).snapped(Vector3.ONE*.01)," closest ",idx," ",(p.joints_now[idx]-g.ball.position).snapped(Vector3.ONE*.01)," ",g.last_kind)
                if g.strike_log.size()>1 and g.strike_log[-1].move=="body" and p.flash>.174:print("body ",g.strike_log[-1])
            if g.phase=="dead" and last_phase!="dead":
                tries+=1
                if held and not continuous:button(false)
                all+=int(g.success_this_point)
                var actual:=Vector2(spot.x-g.human.position.x,spot.z-g.human.position.z).length()
                far=maxf(far,actual)
                if gap<2.28:near_count+=int(g.success_this_point)
                print(mode," ",tries," need ",snapped(gap,.01)," moved ",snapped(actual,.01)," ",g.last_kind," ",g.outcome)
            if g.phase=="live":
                max_step=maxf(max_step,Vector2(pos.x-g.human.position.x,pos.z-g.human.position.z).length())
            pos=g.human.position
            last_phase=g.phase
        if continuous:button(false)
        check(max_step<.075,"no step discontinuity")
        check(tries==8,"all 8 feeds")
        if mode=="receive":check(all>=6,"assisted beginner receives")
        if mode=="set":check(all>=6,"assisted sets")
        if mode=="dive":check(all>=3,"assisted dive")
        saved[mode]=all
        g.show_menu()
    print("Short-footwork results ",saved)
    done()
