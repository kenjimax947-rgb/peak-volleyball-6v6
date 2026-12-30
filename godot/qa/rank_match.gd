extends "res://qa/focus_match.gd"
## Use the live-control match driver with all 104 starting levels applied.
const Ledger=preload("res://growth.gd")

func setup()->void:
    g.growth=Ledger.new(false,true)
    await super.setup()
    tap(KEY_L)
    tap(KEY_END)
    check(g.tour.open_all and g.tour.cursor==118,"last school accessible")
    if "first" in OS.get_cmdline_user_args():tap(KEY_HOME)
    tap(KEY_ENTER)
    check(g.tour.stage==(0 if "first" in OS.get_cmdline_user_args() else 118),"stage chosen")
    # Five-point matches can finish on the trained server's first turn.
    # Use the regulation length to exercise set, handoff, strike and replay.
    if g.tour.stage==118:g.menu_action("length25")
    print("School ",g.tour.school(g.tour.stage),"  skill level ",g.growth.player_level(9))

func run()->void:
    if not "first" in OS.get_cmdline_user_args():
        await super.run()
        return
    # At these ranks an opening server can win before a setter touches
    # the ball. Control that server directly for the first-stage fixture.
    await setup()
    g.rng.seed=7337
    g.menu_action("mode0")
    g.menu_action("shirt7")
    tap(KEY_ENTER)
    var serves:=0
    var previous_score:=[0,0]
    var served:=false
    for f in 24000:
        await physics_frame
        if g.phase=="end":break
        if g.phase=="ready" and g.serving() and g.phase_time>.45 and not served:
            served=true
            click(MOUSE_BUTTON_RIGHT)
        if g.phase=="live" and served:
            if g.last_kind=="serve" and g.last_touch==g.active:
                serves+=1
                print("Serve ",serves," ",snappedf(g.last_speed,.1)," km/h")
                served=false
        if g.phase=="dead":
            served=false
            if g.score!=previous_score:
                print("Score ",g.score," ",g.outcome)
                previous_score=g.score.duplicate()
    check(g.phase=="end" and maxi(g.score[0],g.score[1])>=5 and absi(g.score[0]-g.score[1])>=2,"first stage complete")
    check(serves>0 and g.human.jump_level==99999,"actual user serve by a trained athlete")
    check(g.tour.cleared==int(g.score[0]>g.score[1]) and g.tour.unlocked(118),"earned result and unlocks")
    check(g.growth.available(7)==999999+g.reward_points and g.reward_points>0,"reward posted")
    print("First match ",g.score," serves ",serves)
    await finish_fixture()
