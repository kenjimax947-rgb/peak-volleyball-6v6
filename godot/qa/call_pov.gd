extends "res://qa/quickplay.gd"
## Take the first announced home set through the regular auto controller.
## The button is a request when someone else was named, or confirmation
## when the setter has already named the controlled hitter.
var initial:=-1
var confirmed:=false
var was_called:=false
var prior_conn:=-1
var live_voices:=0
var sent_to_human:=false
var voice_live:=false
var asked_at:=.0

func mark(tag:String)->void:
    print("FRAME ",Engine.get_process_frames()," ",tag," t=",snappedf(g.clock,.01))

func init_flags()->void:
    num=9
    trial="match"
    difficulty=1
    game_seed=714238
    report=false
    var args:=OS.get_cmdline_user_args()
    for item in args:
        if item.begins_with("seed="):game_seed=item.substr(5).to_int()
    g.test_controls=true

func drive()->void:
    if g.phase=="live" and g.calls._voice.playing:
        if not voice_live:
            mark("VOICE "+g.tactics.NAMES[g.tactics.route])
            live_voices+=1
        voice_live=true
    else:voice_live=false
    if g.approach_pending():
        var id:int=g.ball.flight_id
        if initial!=id:
            initial=id
            was_called=g.tactics.hitter==g.active
            mark("ANNOUNCE "+str(g.tactics.hitter)+" "+g.tactics.NAMES[g.tactics.route]+" "+g.tactics.reason)
            confirmed=false
            sent_to_human=false
            asked_at=g.clock
        if not confirmed:
            # Accept an existing route after it has been visible for a beat.
            if was_called and g.clock-asked_at<.29:return
            var before:Vector3=g.approach_target()
            confirmed=true
            super.drive()
            if was_called:check(g.approach_target()==before,"E did not replace the existing call")
            mark("KEYS "+g.tactics.NAMES[g.tactics.route]+" "+g.tactics.reason)
            return
    if g.phase=="live" and g.cpu.duty=="spike" and g.cpu.receiver==g.active and not sent_to_human:
        sent_to_human=true
        mark("DELIVERY "+g.tactics.NAMES[g.tactics.route])
    if g.phase=="live" and g.last_touch==g.active and g.last_kind=="spike" and prior_conn!=g.ball.flight_id:
        prior_conn=g.ball.flight_id
        mark("HIT "+str(snappedf(g.last_speed,.1)))
    super.drive()

func run()->void:
    init_flags()
    await setup()
    g.rng.seed=game_seed
    g.menu_action("shirt9")
    g.menu_action("mode0")
    g.tour.cleared=roundi(.5*(g.tour.SCHOOLS.size()-1))
    g.tour.select(g.tour.frontier())
    tap(KEY_ENTER)
    await physics_frame
    mark("MATCH")
    for i in 9500:
        await physics_frame
        if g.phase=="dead" and speed_log.size()>0:
            mark("POINT "+str(g.score))
            break
        if g.phase=="end":break
        drive()
    check(not g.third_person and g.active==3 and not g.autopilot,"first person #9")
    check(not speed_log.is_empty() and live_voices>=1,"heard call and attacked")
    check(not g.calls._voice.playing,"no voice after whistle")
    for i in 58:await process_frame
    mark("END")
    await finish_fixture()
