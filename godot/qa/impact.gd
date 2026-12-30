extends "res://qa/fixture.gd"
## Take standard, power and roll-shot approaches with the same retail inputs
## and the same seed. Capture actual post-contact velocity and time scale.
const Air=preload("res://air.gd")
func take(style:String,n:int,feed:int=0)->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("feed"+str(feed))
    g.rng.seed=23071
    tap(KEY_ENTER)
    var contacts:=0
    var winners:=0
    var top:=0.
    for i in n:
        for tick in 360:
            if g.phase=="ready":break
            await physics_frame
        var far:bool=feed==2 and i>0
        var first:Vector3=g.human.position
        var goal:Vector3=g.approach_target()
        for _delay in 211 if far else 273 if style=="idle" else 8:await physics_frame
        if style=="idle":motion(1.,0.)
        check(g.phase=="ready","a ready player can initiate a rally")
        var start:float=g.clock
        var before:int=g.airborne_hits
        match style:
            "power":tap(KEY_E)
            "cut":tap(KEY_Q)
            "tip":click(MOUSE_BUTTON_RIGHT)
            "space":tap(KEY_SPACE)
            _:click()
        var at_hit:=-1.
        var velocity:=Vector3.ZERO
        var predicted:=Vector3.ZERO
        var risk:=false
        var aim:=Vector3.ZERO
        var over:=false
        var landed:=false
        var sounded:=false
        var rate:=1.
        var spike_time:=-1.
        var max_step:=.0
        var prev:=first
        for tick in 1000:
            await physics_frame
            if g.phase=="live" and spike_time<0.:spike_time=g.clock
            if g.focus:rate=minf(rate,Engine.time_scale)
            max_step=maxf(max_step,Air.horizontal(g.human.position-prev).length())
            prev=g.human.position
            if g.human.airborne and not g.human.contact_used and g.airborne_hits==before and g.cpu.arrival-g.clock>.043:
                # _process draws the target only after both the physics
                # world and player have advanced. Check the shown marker.
                if g.view.pointer.is_finite():
                    predicted=g.view.pointer
                    risk=not g.view.aim_valid
            if g.airborne_hits>before and at_hit<0.:
                at_hit=g.clock
                velocity=g.strike_log[-1].v
                aim=Air.outgoing(g.strike_log[-1].at,velocity,g.strike_log[-1].spin).p
                var tag:=("hammer" if velocity.length()*3.6>=86. else "smash") if style=="power" else "tip" if style=="tip" else "spike"
                check(g.last_impact==tag,"shot sound follows style")
                check(absf(Engine.time_scale-1.)<.001,"instant release to normal speed")
                check(absf(g.ball.linear_velocity.length()-velocity.length())<.7,"real ball velocity %s vs %s"%[g.ball.linear_velocity,velocity])
                contacts+=1
                top=maxf(top,velocity.length()*3.6)
            if g.ball.position.z<-.15:over=true
            if at_hit>0. and g.human.landing>0.:
                landed=true
                sounded=sounded or g.last_foley=="land"
            if g.phase=="dead":break
        var flight:float=g.clock-at_hit
        for tick in 68:
            if landed:break
            await physics_frame
            landed=g.human.landing>0.
            sounded=sounded or g.last_foley=="land"
        var won:bool=g.success_this_point
        if won:
            check(g.impact.landed(g),"actual floor marker only after a landing")
            check(Air.horizontal(g.last_floor-aim).length()<.17,"Jolt agrees with measured launch")
            check(Air.horizontal(g.last_floor-predicted).length()<.35,"shown marker tracks clean "+style+" shot")
            if style!="tip":
                check(g.impact.measured_landing(g) and absf(g.impact.last_speed-velocity.length()*3.6)<.03,"radar live speed")
        elif g.last_was_net:check(risk,"blocked path shows red ring")
        if style=="power" and i==3:check(flight<.31,"high contact has a fast descent")
        if won:winners+=1
        print(style,"#",i+1," v=",snapped(velocity.length()*3.6,.1)," km/h launch=",snapped(spike_time-start,.01)," range=",snapped(first.distance_to(goal),.01)," t=",snapped(flight,.01)," hit=",snapped(at_hit-spike_time,.01)," floor=",g.last_floor.snapped(Vector3.ONE*.01)," predicted=",predicted.snapped(Vector3.ONE*.01)," ",g.outcome)
        check(max_step<.13 and g.phase=="dead","approach on ground motor")
        check(landed and sounded,"shoe landing follows jump")
        check(at_hit>0. and rate<.8,"connected with aiming phase")
        if far:check(spike_time-start>.4,"late tap permits a real long approach")
        if i==0:
            if style=="power":check(velocity.length()>27.7,"heavy hit above 100 km/h")
            elif style=="tip":check(velocity.length()<10.,"gentle tip")
            else:check(velocity.length()>21.5,"attacking velocity")
            check(over,"ball can clear net")
    print("SUMMARY ",style," ",contacts," / ",n," wins ",winners," top ",snapped(top,.1))
    check(contacts==n and winners>=ceili(n*.75),"one press "+style+" ordinary landing")
func run()->void:
    await setup()
    var quick:bool="quick" in OS.get_cmdline_user_args()
    await take("main",1 if quick else 8)
    await take("power",1 if quick else 8)
    await take("cut",1 if quick else 8)
    await take("tip",8 if "tips" in OS.get_cmdline_user_args() else 1)
    await take("idle",1)
    await take("space",2,2)
    done()
