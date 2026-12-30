extends "res://qa/fixture.gd"
## Compare the risk ring with the unedited Jolt result on the same feed.
## Start with the early lead and retain the chosen wrist angle to touchdown.
func hit_at(pitch:float)->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.rng.seed=23071
    tap(KEY_ENTER)
    for k in 16:await physics_frame
    click()
    var issued:=false
    var valid:=false
    var margin:=99.
    var measured:=99.
    var mark:=Vector3.INF
    for tick in 1100:
        await physics_frame
        if g.phase=="dead":break
        if g.human.airborne and g.focus and not issued and g.cpu.arrival-g.clock<.215:
            motion(0.,(g.shot_pitch-pitch)/(.0028*.734*g.aim_sensitivity))
            issued=true
        if issued and g.focus and g.view.pointer.is_finite() and g.cpu.arrival-g.clock>.051:
            valid=g.view.aim_valid
            mark=g.view.pointer
            margin=g.projected_shot().clearance
        if not g.strike_log.is_empty():
            var strike:Dictionary=g.strike_log.back()
            measured=g.Air.outgoing(strike.at,strike.v,strike.spin).clearance
    print("angle ",pitch," hit ",g.airborne_hits," risk ",not valid," predicted ",margin," measured ",measured," last ",g.outcome," net ",g.last_was_net," mark ",mark," floor ",g.last_floor)
    check(g.phase=="dead" and issued and g.airborne_hits==1 and mark.is_finite(),"completed approach at "+str(pitch))
    check(absf(margin-measured)<.12,"net forecast follows hand strike")
    if pitch<-.5:check(g.last_was_net and not valid and margin<.0,"red ring precedes net collision")
    else:check(valid and margin>.0 and g.success_this_point and g.Air.horizontal(g.last_floor-mark).length()<.35,"safe trajectory reaches ring")

func run()->void:
    await setup()
    await hit_at(-.58)
    await hit_at(-.13)
    await finish_fixture()

