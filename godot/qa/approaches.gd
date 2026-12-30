extends "res://qa/play.gd"
## End-to-end training through InputEvents only. The same exercise can be
## recorded with --write-movie. No teleports, live-ball overrides or retakes.
var recording:=false
var show_menu:=false
var flight_times:=[]
var actual_hits:=[]
var actual_land:=[]
var good:=0
var leaked:=false
var formats:=["main","power","cut","tip","main","main","main","main"]
# Only the attacker's aim is scripted. The setter chooses the approach.
var wrist:=[
    [-.432,-.169],[.359,-.176],[-.012,.019],[.085,-.18],
    [-.29,-.112],[.32,.03],[-.205,-.18],[-.23,-.184]
]
func run()->void:
    recording="movie" in OS.get_cmdline_user_args()
    show_menu="menu" in OS.get_cmdline_user_args()
    await setup()
    # For the unassisted locomotion checks use the manual timing option.
    if not recording and g.assist.enabled:tap_helper()
    if show_menu:
        await frames(42)
        await ui("shirt3")
        await frames(34)
        await ui("shirt12")
        await frames(35)
        await ui("shirt7")
        await frames(32)
        await ui("shirt9")
        await ui("mode1")
        await frames(37)
        await ui("start")
    else:
        g.menu_action("shirt9")
        g.menu_action("mode1")
        tap(KEY_ENTER)
    var ready:=false
    var last_hit:=0
    var start:=Vector3.ZERO
    var seen_ball:=false
    var fired:=false
    var lift:=false
    var has_demo:=false
    var made_shot:=false
    var wanted:=Vector3.ZERO
    var requested:=Vector3.ZERO
    var release:=Vector3.ZERO
    var predicted:=Vector3.ZERO
    var warning:=false
    var id:=-1
    var late:=0
    var trigger:=.136
    var first:=false
    var replayed:={}
    var took_off:=Vector3.ZERO
    for i in 18100:
        await physics_frame
        if g.phase=="end":break
        if g.replaying:continue
        if g.phase=="dead":
            if id!=last_hit:continue
            if not ready:continue
            if not first:
                first=true
                var tag:String="miss"
                var speed:=.0
                if not g.strike_log.is_empty() and g.strike_log.size()>actual_hits.size():
                    var data:Dictionary=g.strike_log[-1]
                    actual_hits.append(data.at)
                    actual_land.append(g.last_floor)
                    tag=g.SKILLS[data.move]
                    speed=data.v.length()
                print("shot ",id+1," run ",start.snapped(Vector3.ONE*.01)," jump ",took_off.snapped(Vector3.ONE*.01)," set ",release.snapped(Vector3.ONE*.01)," ",tag," ",snapped(speed,.1)," -> ",g.outcome," ",g.last_floor.snapped(Vector3.ONE*.01),"  forecast ",predicted.snapped(Vector3.ONE*.01)," risk ",warning)
                if g.success_this_point:good+=1
                if id==6:check(tag=="miss","leaving the path must miss")
                if id==7:check(tag=="miss","not swinging must miss")
                if recording and id in [0,2] and not replayed.has(id):
                    replayed[id]=true
                    await frames(21)
                    tap(KEY_F6)
                    continue
            if recording and id>=2 and g.phase_time>.8:
                done()
                return
            continue
        if g.phase=="ready" and id!=g.attempts:
            id=g.attempts
            last_hit=id
            ready=true
            fired=false
            lift=false
            seen_ball=false
            first=false
            made_shot=false
            has_demo=false
            took_off=Vector3.ZERO
            start=g.human.position
            wanted=g.approach_target()
            check(wanted.is_finite(),"announced lane before release")
            if recording and id==1:tap(KEY_F5)
            if recording and id==2:tap(KEY_F5)
        if g.phase=="ready":
            var d:=Air.horizontal(wanted-g.human.position)
            walk(d)
            var close:bool=d.length()<1.74 and g.phase_time>.44
            if (close or (d.length()<.19 and g.human.velocity.length()<.35)) and not fired:
                click()
                fired=true
            continue
        if g.phase!="live":continue
        var eta:float=g.cpu.arrival-g.clock
        if not seen_ball:
            seen_ball=true
            release=g.cpu.predicted
        var remaining:=Air.horizontal(g.cpu.stance-g.human.position)
        if id==6:remaining=Vector3(4.2,0,2.5)
        walk(remaining if not lift else Vector3.ZERO)
        if eta<=.47 and not lift:
            lift=true
            tap(KEY_SPACE)
        if g.human.airborne and not has_demo:
            has_demo=true
            took_off=g.human.takeoff
            flight_times.append(g.clock)
        if g.focus and eta>.139:
            var yaw:float=wrist[id][0]
            var pitch:float=wrist[id][1]
            aim(lerpf(g.shot_yaw,yaw,.08),lerpf(g.shot_pitch,pitch,.08))
        if eta<=trigger and not made_shot:
            made_shot=true
            predicted=g.view.pointer
            warning=not g.view.aim_valid
            if id!=7:
                match formats[id]:
                    "main":click()
                    "power":tap(KEY_E)
                    "cut":tap(KEY_Q)
                    "tip":click(MOUSE_BUTTON_RIGHT)
        if g.cpu.predicted!=release and g.strike_log.is_empty():leaked=true
    check(not leaked,"unchanged ball plan after feed")
    check(flight_times.size()==8,"free jumps")
    check(g.attempts==8 and g.airborne_hits>=4,"manual attack")
    if actual_hits.size()>=3:
        check(actual_hits[0].x< -2.6 and actual_hits[1].x>2.45,"left/right court contact")
        check(actual_hits[2].z>3.25,"back-court contact")
    check(good>=3,"at least three points")
    print("Report ",g.attempts," rounds, ",good," legal winners, ",g.airborne_hits," hits")
    done()
func tap_helper()->void:g.menu_action("assist2")
func frames(n:int)->void:
    for _frame in n:await process_frame
