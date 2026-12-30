extends "res://qa/fixture.gd"
## A real set, approach, swing and floor. Separate a clean floor kill from
## the looser conditions that count as a successful drill in the UI.
const Air=preload("res://air.gd")
var flags:=OS.get_cmdline_user_args()
var stats:={}
func run()->void:
    await setup()
    var seeds:=[23071,714238,349159,8117] if "full" in flags else [23071]
    for guarded in [false,true]:
        if not guarded and "guard" in flags:continue
        if guarded and "solo" in flags:continue
        for seed_value in seeds:
            await set_of_eight(seed_value,guarded)
    for id in stats:print("METRICS ",id," ",stats[id])
    done()
func add(id:String,k:String,n:int=1)->void:
    if not stats.has(id):stats[id]={}
    stats[id][k]=stats[id].get(k,0)+n
func set_of_eight(seed_value:int,guarded:bool)->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt3" if "middle" in flags else "shirt9")
    g.menu_action("mode1")
    g.menu_action("feed0")
    if guarded!=g.training_defense:g.menu_action("defense")
    g.rng.seed=seed_value
    tap(KEY_ENTER)
    for i in 8:
        for k in 370:
            if g.phase=="ready":break
            await physics_frame
        var front:bool=g.cpu.routes.drill_lane in [2,3,4]
        var id:=("guarded" if guarded else "open")+("Front" if front else "Back")
        add(id,"trials")
        for k in 8:await physics_frame
        var before:int=g.airborne_hits
        var touched:=-1.
        var stroke:={}
        var point:=Vector3.INF
        var net:=Vector3.INF
        var risk:=false
        var manual:=false
        var next:=""
        var tilt:=.0
        var grip:=.0
        if "plain" in flags:click()
        else:tap(KEY_E)
        for k in 1350:
            await physics_frame
            if g.focus and not manual and g.cpu.arrival-g.clock<.24:
                if "deep" in flags:motion(.0,-60.)
                if "short" in flags:motion(.0,51.)
                manual=true
            if g.human.airborne and not g.human.contact_used and g.airborne_hits==before and g.cpu.arrival-g.clock>.043 and g.view.pointer.is_finite():
                point=g.view.pointer
                risk=not g.view.aim_valid
            if g.airborne_hits>before and touched<0.:
                touched=g.clock
                stroke=g.strike_log[-1]
                tilt=g.shot_pitch
                grip=g.human.model.grip
                net=Air.outgoing(stroke.at,stroke.v,stroke.spin).net
                add(id,"contact")
            if touched>=0. and g.last_touch!=g.active and next=="":
                next=g.last_kind
                add(id,next)
                if "diagnose" in flags:
                    var defender=g.athletes[g.last_touch]
                    var strike:Dictionary=g.strike_log[-1]
                    print("defender ",defender.uid," ",next," pos ",defender.position.snapped(Vector3.ONE*.01)," part ",strike.part," at ",strike.at.snapped(Vector3.ONE*.01))
            if g.phase=="dead":break
        check(g.phase=="dead","ordinary rally completed")
        var clean:bool=touched>=0. and g.last_touch==g.active and g.last_kind=="spike" and g.winner==0 and not g.last_was_net and g.last_floor.is_finite()
        if clean:
            var duration:float=g.clock-g.phase_time-touched
            add(id,"clean")
            if -g.last_floor.z<=3.6 and -g.last_floor.z>=0.:add(id,"inside36")
            if -g.last_floor.z<=3. and -g.last_floor.z>=0.:add(id,"inside3")
            if duration<.225:add(id,"under225")
            if risk:add(id,"falseWarning")
            if Air.horizontal(g.last_floor-point).length()>.38:add(id,"forecastError")
            check(Air.in_bounds(g.last_floor) and g.last_floor.z<0.,"clean winners in bounds")
        if g.last_was_net:add(id,"net")
        if g.success_this_point:add(id,"practicePoint")
        if "detail" in flags:
            if touched<0.:print(id,i," miss ",g.outcome)
            else:
                print(id,i," at ",stroke.at.snapped(Vector3.ONE*.01)," v ",stroke.v.snapped(Vector3.ONE*.1)," q ",snapped(stroke.q,.01)," strain ",snapped(stroke.strain,.01)," tilt ",snapped(tilt,.01)," net ",snapped(net.y,.01)," flight ",snapped(g.clock-touched,.01)," z ",snapped(g.last_floor.z,.01)," ",next," ",g.outcome)
