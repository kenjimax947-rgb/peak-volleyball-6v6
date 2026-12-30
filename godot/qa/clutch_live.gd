extends "res://qa/play.gd"
## Run a real cup with only production player inputs. The decision policy
## alternates lanes at the set and plays a tip when the corners are covered.
var call_id:=-1
var aim_id:=-1
var moved_id:=-1
var planned:=0
var style:=""
var matches:=0
var calls:=0
var struck:=0
var read_count:=0
var serve_count:=0
var all_points:=0
var selects:=[]
var last_touch_id:=-1
var match_factor:=0
var prefix:="duel33/live-"
var photos:={}
var same:=false
var forcing_key:=0

func run()->void:
    report=false
    await setup()
    var args:=OS.get_cmdline_user_args()
    g.rng.seed=714238 if args.size()<1 else int(args[0])
    g.clutch._rng.seed=60334
    want_shots="images" in args and DisplayServer.get_name()!="headless"
    if "line" in args:forcing_key=1
    elif "middle" in args:forcing_key=2
    elif "right" in args:forcing_key=3
    same=forcing_key>0
    if same:prefix="duel33/single%d-"%forcing_key
    if want_shots:
        root.size=Vector2i(1280,720)
        await grab(prefix+"lobby")
    var total:int=g.scout.tickets
    var original:int=g.tour.cleared
    tap(KEY_V)
    tap(KEY_1)
    var due:=7 if not same else 1
    while matches<due:
        var playing:int=g.game_serial
        check(g.phase=="ready" and g.clutch.playing and g.score[0]>0,"starts at a late score")
        var before=g.clutch.current
        check(g.clutch.points_played(g.score)==0,"opening score is not the rally counter")
        tap(KEY_7 if before.style==3 else KEY_9 if before.style==4 else KEY_8)
        var target:int=g.clutch.wins
        var limit:=65000
        var seen_points:=0
        var previous_phase:="ready"
        steps=0
        while g.phase!="end" and steps<limit:
            await physics_frame
            steps+=1
            if g.phase=="dead" and previous_phase!="dead":
                seen_points+=1
                count+=1
            previous_phase=g.phase
            if g.phase=="end":break
            drive()
            if want_shots:
                if g.phase=="ready":
                    if g.human.zone==4:take("receive")
                    if g.serving():take("serve")
                if g.cpu.rival.press!="" and g.phase=="live":take("pressure")
                if g.approach_pending() and g.plan.lane!=0:take("call")
                if g.phase=="live" and g.focus and g.plan.lane!=0:take("swing")
                if g.phase=="live" and g.touch_total>=9:take("rally")
        if g.phase!="end":
            check(false,"complete within limit")
            break
        matches+=1
        read_count+=g.cpu.rival.reads
        all_points+=seen_points
        var won:bool=g.score[0]>g.score[1]
        check(g.game_serial==playing and g.clutch.wins==target+int(won),"finish once")
        check(maxi(g.score[0],g.score[1])>=before.goal and absi(g.score[0]-g.score[1])>=2,"win by two")
        check(g.score[0]+g.score[1]==before.home+before.away+seen_points,"rally scoring")
        check(g.clutch.points_played(g.score)==seen_points and g.report.best_index in range(1,seen_points+1),"broadcast and replay number actual rallies")
        check(g.tour.cleared==original and g.scout.tickets==total+g.clutch.stars,"tour unaffected, one award per win")
        print("Leg ",target+1," ",before.name," from ",before.home,"-",before.away," to ",g.score," played ",seen_points," contacts ",g.strike_log.size()," pressure ",g.cpu.rival.reads," changes ",g.cpu.rival.switches," picks ",g.plan.selected_shots)
        if want_shots:await grab(prefix+"finish"+str(matches))
        if g.clutch.wins==3 or matches==due:break
        tap(KEY_ENTER)
        if won:
            check(g.pause_panel=="clutch","next opponent")
            tap(KEY_1)
        call_id=-1
        aim_id=-1
        last_touch_id=-1
        moved_id=-1
        played=-1
        jumped=-1
        planned=0
    print("Cup played ",matches," matches ",all_points," points; calls ",calls," hits ",struck," choices ",selects," pressure ",read_count," wins ",g.clutch.wins," stars ",g.clutch.stars)
    check(matches>0 and all_points>0,"cup played")
    check(struck>0 and not selects.is_empty(),"live lane attacks")
    if not same:check(selects.size()>=2,"uses multiple lanes")
    await finish_fixture()

func take(tag:String)->void:
    if photos.has(tag):return
    photos[tag]=true
    grab.call_deferred(prefix+tag)

func drive()->void:
    var fid:int=g.ball.flight_id
    if g.last_touch==g.active and g.last_kind in ["spike","tip"] and last_touch_id!=fid:
        last_touch_id=fid
        struck+=1
        if not selects.has(g.plan.last_lane):selects.append(g.plan.last_lane)
        var ev:Dictionary=g.strike_log.back()
        var drop:=Air.outgoing(ev.at,ev.v,ev.spin)
        print("shot ",g.plan.last_lane," ",ev.take," gap ",snappedf(ev.at.z,.01)," x ",snappedf(ev.at.x,.01)," -> ",drop.p.snappedf(.01)," clearance ",snappedf(drop.clearance,.01))
    if g.serving():
        if g.phase=="ready" and g.phase_time>.43:
            serve_count+=1
            tap(KEY_1 if serve_count%2 else KEY_3)
            button(true)
        elif g.phase=="toss" and g.holding and g.charge>.63:button(false)
        return
    if g.approach_pending():
        walk(Vector3.ZERO)
        if call_id!=fid and g.cpu.arrival-g.clock<1.48:
            call_id=fid
            planned=forcing_key if same else (calls%3+1)
            if not same and g.cpu.rival.press in ["left","right"]:planned=3 if g.cpu.rival.press=="left" else 1
            calls+=1
            tap((KEY_0+planned) as Key)
            check(g.plan.lane==planned,"preselect lane on approach")
            style="tip" if not same and calls%5==0 else "power"
            if style=="power":tap(KEY_E)
            else:click(MOUSE_BUTTON_RIGHT)
        return
    if g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty=="spike":
        walk(Vector3.ZERO)
        if aim_id!=fid:
            aim_id=fid
            if g.plan.lane==0:
                tap((KEY_0+(planned if planned>0 else forcing_key if same else 2)) as Key)
                tap(KEY_E)
        return
    super.drive()
