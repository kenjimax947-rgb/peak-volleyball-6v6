extends "res://qa/fixture.gd"
## Render + input integration. The test plays with keyboard and mouse events.
## No changes to body positions, impulses, referee state or clocks.
const Air=preload("res://air.gd")
var count:=0
var travel:=0.
var jumped:=-1
var played:=-1
var seen:=-1
var previous:=""
var num:=9
var steps:=0
var trial:="match"
var last_report:=""
var last_spot:=Vector3.ZERO
var high:=false
var report:=true
var want_shots:=false
var contacted:={}
var swings:=0
var has_checked:=false
var saw_hold:=false
var aim_count:=0
var hold_early:=false
var preparing:=false
var from_pass:=-1
var queued_hits:=0
var started:=false
var game_seed:=714238
var difficulty:=1
var task_log:=""
var shots:Dictionary={}
var seen_zones:={}
func init_flags()->void:
    var args:=OS.get_cmdline_user_args()
    if args.size():num=int(args[0])
    if args.size()>1:trial=args[1]
    if args.size()>2:difficulty=int(args[2])
    if args.size()>3:game_seed=int(args[3])
    report="quiet" not in args
    hold_early="early" in args
    want_shots="images" in args
func run()->void:
    init_flags()
    await setup()
    g.rng.seed=game_seed
    var options:=OS.get_cmdline_user_args()
    var high_contacts:=[]
    var last_attack:=-1
    var trained:bool="sky" in options or "sky9" in options or "trained" in options or "sky1000" in options
    if trained:
        for n in g.growth.SHIRTS:
            if "sky9" in options and n!=9:continue
            if "trained" in options:
                for stat in 8:train_to(n,stat,TRAINED_RANKS[stat])
            else:train_to(n,2,1000 if "sky1000" in options else 160)
    g.menu_action("shirt"+str(num))
    g.menu_action("mode"+str(g.DRILLS.find(trial)))
    # Sample three points on the campaign curve without changing real saves.
    if trial=="match":
        g.tour.cleared=roundi(clampi(difficulty,0,2)*.5*(g.tour.SCHOOLS.size()-1))
        g.tour.select(g.tour.frontier())
    tap(KEY_ENTER)
    await physics_frame
    check(g.phase=="ready","enter to start")
    last_spot=g.human.position
    var rally_slot:int=g.active
    var limit:=125000 if trial=="match" and g.goal>=25 else 56500
    while g.phase!="end" and steps<limit:
        await physics_frame
        steps+=1
        var p=g.human
        if g.last_team==0 and g.last_kind in ["spike","tip"] and last_attack!=g.ball.flight_id:
            last_attack=g.ball.flight_id
            var hitter=g.athletes[g.last_touch]
            if hitter.jump_level>=160:
                var strike:Dictionary=g.strike_log.back()
                high_contacts.append([hitter.number(),snapped(strike.at.y,.01)])
                check(strike.at.y>5.55 and hitter.position.y>3.6,"upgraded player actually contacts overhead")
        var expected_number:=num
        if trial=="match" and num in [3,5,6,14,18]:
            var slot:int=(2 if g.rotations[0] in [2,3,4] else 5) if num==18 else g.Roster.slot(num)
            # The winning side-out increments the next rotation in point().
            # No new lineup occurs during the celebration or the final report.
            if g.phase in ["dead","end"]:slot=rally_slot
            else:rally_slot=slot
            var covered:bool=p.zone in [5,6] or (p.zone==1 and p.uid!=g.server)
            expected_number=18 if covered and not g.libero_rest else g.Roster.number(g.field_starters[slot])
            if p.uid!=slot:check(false,"controller at %d, expected %d during %s, %s"%[p.uid,slot,g.phase,g.score])
        if not p.human or p.number()!=expected_number:
            check(false,"selected athlete changed")
            break
        seen_zones[p.zone]=true
        if g.phase!=previous:
            if g.phase=="ready":last_spot=p.position
            if g.phase=="dead":
                count+=1
                if report:print("point ",count," ",g.score," ",g.outcome," ",task_log)
                task_log=""
            if g.phase=="ready":started=false
            previous=g.phase
        if g.phase=="end":break
        var delta:=Air.horizontal(p.position-last_spot).length()
        if delta>.16:
            check(false,"player jumped horizontally by "+str(delta))
            break
        travel+=delta
        last_spot=p.position
        if g.last_touch==g.active and g.ball.flight_id!=seen:
            var move:String=g.last_kind
            seen=g.ball.flight_id
            contacted[move]=contacted.get(move,0)+1
            task_log+=" ✓"+move
            if report:print("    played ",move," at ",g.ball.position.snapped(Vector3.ONE*.01)," from ",p.takeoff.snapped(Vector3.ONE*.01))
        drive()
        if want_shots and not shots.has("first") and g.phase=="ready":
            shots["first"]=true
            take_photo.call_deferred("first")
        if want_shots and not shots.has("focus") and g.focus and g.cpu.arrival-g.clock<.19:
            shots["focus"]=true
            take_photo.call_deferred("focus")
        if want_shots and not shots.has("dig") and g.phase=="live" and p.action=="dig" and p.swing>-.04:
            shots["dig"]=true
            take_photo.call_deferred("dig")
    if want_shots:await grab("G-result")
    if trial=="match":
        check(g.phase=="end" and maxi(g.score[0],g.score[1])>=5 and absi(g.score[0]-g.score[1])>=2,"legal score")
        check(travel>1. and not g.autopilot,"human input")
    else:check(g.phase=="end" and (g.attempts==8 or trial=="rush"),"training end")
    if hold_early:
        print("Early holds from first pass to spike ",queued_hits)
        check(queued_hits>0 and g.airborne_hits>0,"early hold covers team set and jump")
    if not contacted:check(false,"did not touch the ball")
    if trained:
        print("High contacts: ",high_contacts)
        check(not high_contacts.is_empty(),"high jump used in live play")
    print("Finished ",num," ",trial," ",g.score," steps ",steps," played ",count," shots ",contacted," jump ",g.approaches," focus ",aim_count," airborne ",g.airborne_hits," swings ",swings," run ",snapped(travel,.1)," zones ",seen_zones.keys()," success ",g.successes," / ",g.attempts)
    done()
func take_photo(id:String)->void:
    await grab("G-play-"+id)
func walk(delta:Vector3)->void:
    var v:=Air.horizontal(g.human.velocity)
    # Zero means hands off the movement keys, including during an assisted
    # run. Otherwise anticipate the manual motor's stopping distance.
    var r:Vector3=delta if delta.is_zero_approx() else delta-v*v.length()/(2.*g.human.RUN_BRAKE)
    key(KEY_SHIFT,delta.length()>1.58)
    key(KEY_A,r.x<-.088)
    key(KEY_D,r.x>.088)
    key(KEY_W,r.z<-.088)
    key(KEY_S,r.z>.088)
func aim(yaw:float,pitch:float)->void:
    var x:float=(g.shot_yaw-yaw)/(.0028*g.aim_sensitivity)
    var y:float=(g.shot_pitch-pitch)/(.0028*.734*g.aim_sensitivity)
    motion(x,y)
func drive()->void:
    var p=g.human
    var ai=g.cpu
    var distance:=Vector3.ZERO
    var flight:int=g.ball.flight_id
    if hold_early and preparing:
        if g.phase!="live" or not ((ai.duty=="set" and flight==from_pass) or (ai.duty=="spike" and ai.receiver==p.uid)):
            button(false)
            preparing=false
    if g.serving():
        if g.phase=="ready" and g.phase_time>.41:
            aim(.075 if count%2==0 else .224,-.113)
            button(true)
            saw_hold=true
        elif g.phase=="toss" and g.holding and g.charge>.644:button(false)
    elif g.phase=="ready" and trial=="set" and g.phase_time>.5 and not started:
        click(MOUSE_BUTTON_RIGHT)
        started=true
    elif g.phase=="ready" and trial=="spike" and g.phase_time>.98 and not started:
        click()
        started=true
    if g.phase=="live":
        var eta:float=ai.arrival-g.clock
        if g.active in ai.wall and not p.airborne and p.prep<0.:
            distance=Air.horizontal(ai.assignments[g.active]-p.position)
            if ai.wall_at-g.clock<=.462 and jumped!=flight:
                task_log+=" R"
                tap(KEY_R)
                jumped=flight
        elif g.active==ai.receiver and eta>-.16:
            if eta>.117 and p.prep<0. and not p.airborne:
                distance=Air.horizontal(ai.stance-p.position)
            match ai.duty:
                "spike":
                    if preparing and eta<.23 and jumped!=flight:
                        check(p.airborne or p.prep>=0.,"left held before set must jump")
                        jumped=flight
                        queued_hits+=1
                    if not preparing and eta<=.469+p.hang_extra and jumped!=flight:
                        tap(KEY_SPACE)
                        jumped=flight
                        task_log+=" jump"
                    if p.airborne and g.focus and eta<.238 and aim_count!=flight:
                        var pitch:float=clampf(-.152+.066*(p.position.z-1.2),-.204,.112)
                        aim(clampf(p.position.x*.103,-.45,.43),pitch)
                        aim_count=flight
                    if not preparing and eta<=.137 and played!=flight:
                        task_log+=" L"
                        click()
                        played=flight
                        swings+=1
                "set","dig","dive":
                    if eta<={"set":.122,"dig":.115,"dive":.236}[ai.duty] and played!=flight:
                        if ai.duty=="set":click(MOUSE_BUTTON_RIGHT)
                        elif ai.duty=="dig":click()
                        else:tap(KEY_F)
                        played=flight
                        task_log+=" "+ai.duty
        elif ai.prepares_attack and ai.receiver in range(0,6) and num not in [12,1,18]:
            if g.approach_pending():distance=Air.horizontal(g.approach_target()-p.position)
            if not g.pass_call:tap(KEY_C)
            if hold_early and not preparing:
                from_pass=flight
                preparing=true
                button(true)
            if not task_log.ends_with(" C"):task_log+=" C"
        elif p.uid in ai.support and ai.duty!="set" and trial=="match":
            distance=Air.horizontal(ai.support[p.uid]-p.position)
    walk(distance)
