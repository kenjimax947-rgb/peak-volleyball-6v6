extends "res://qa/play.gd"
## Full single-player match with regular inputs. Read the opposition from
## the same HUD as a player. No access to future landings or AI targets.
var trial_id:=0
var series:={}
var levels:={}
var walls:={}
var reads:=0
var held_key:=false
var asked:=-1
var launch:=-1
var swung:=false
var lane:=0
var target:=0
var changes:=0
var record_time:=-1.
var learnings:={}
var own:={}
var last_score:=-1
var frame_dump:=false
var quiet:=false
var photo:={}
var shot_pending:=false
var jumps:=0
var swing_totals:={}
var active_shots:=0
var locked:=""
var run_name:=""
var film:=false

func init_flags()->void:
    super.init_flags()
    var args:=OS.get_cmdline_user_args()
    g.match_length=25 if "long" in args else 5 if "short" in args else 11
    frame_dump="stage" in args and DisplayServer.get_name()!="headless"
    film="movie" in args
    quiet="quiet" in args
    if frame_dump:
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"feel34/live"))
        if "small" in args:root.size=Vector2i(800,450)

func save_photo(id:String)->void:
    if not frame_dump or photo.has(id) or shot_pending:return
    shot_pending=true
    photo[id]=true
    await grab("feel34/live/"+id+("-mini" if root.size.x<1000 else ""))
    shot_pending=false

func observe()->void:
    if not own.is_empty() and (g.phase=="dead" or g.last_touch_time!=record_time):
        var result:String=g.last_kind
        if g.phase=="dead" and g.last_touch==g.active:
            result="直接得分" if g.winner==0 else "触网" if g.last_was_net else g.outcome
        var key:String=own.key
        if not learnings.has(key):learnings[key]={}
        var by_key:Dictionary=learnings[key]
        by_key[result]=by_key.get(result,0)+1
        own.clear()
    if g.phase=="dead" and last_score!=count:
        last_score=count
        if film:print("CUE ",Engine.get_process_frames()," point ",g.score," ",g.point_label())
        if g.point_label()=="打手出界":
            check(g.last_kind=="block" and g.winner!=g.last_team,"real wipe off a block")
            save_photo("wipe")
    if g.last_touch_time==record_time or g.last_touch!=g.active or g.last_kind not in ["spike","tip"]:return
    record_time=g.last_touch_time
    var ev:Dictionary=g.strike_log[-1]
    var actual:String=ev.get("timing","")
    var high:bool=g.human.zone in [2,3,4]
    var floor_side:="前排" if high else "后排"
    if not high:check(g.human.takeoff.z>=3.,"rear takeoff")
    series[actual]=series.get(actual,0)+1
    var label:String=floor_side+actual
    levels[label]=levels.get(label,0)+1
    own={"key":label}
    var estimate:=Air.outgoing(ev.at,ev.v,ev.spin)
    active_shots+=1
    check(not swing_totals.has(record_time),"one release per actual contact")
    swing_totals[record_time]=true
    if locked!="":check(locked==actual,"contact style "+actual+" matches release "+locked)
    if not quiet:print("LIVE ",trial_id," ",run_name," ",floor_side," ",actual," lane ",lane," ",snappedf(ev.v.length()*3.6,.1)," km/h height ",snappedf(ev.at.y,.01)," forecast ",estimate.p.snappedf(.01)," clearance ",snappedf(estimate.clearance,.01))
    locked=""

func end_hold()->void:
    if held_key:button(false)
    held_key=false

func drive()->void:
    observe()
    var c=g.cpu
    var s=g.assist.swing
    var f:int=g.ball.flight_id
    if g.approach_pending():
        walk(Vector3.ZERO)
        if asked!=f:
            end_hold()
            asked=f
            button(true)
            held_key=true
            check(s.held and not s.reading(g),"next attack buffered even while finishing a block")
            if not s.held and not quiet:print("DECLINE request ",f," ",g.human.action," airborne ",g.human.airborne," blocking ",g.human.blocking," valid ",s.eligible(g)," old ",s.committed)
            if film and g.tactics.waiting(g) and g.tactics.hitter!=g.active:
                print("CUE ",Engine.get_process_frames()," change ",g.tactics.reason)
        if g.tactics.waiting(g) and g.tactics.hitter!=g.active and g.pass_call:
            check(not g.plan.can_aim(g),"a decoy cannot aim the teammate's spike")
            save_photo("transfer")
        return
    if g.phase=="live" and c.receiver==g.active and c.duty=="spike":
        walk(Vector3.ZERO)
        var eta:float=c.arrival-g.clock
        if launch!=f:
            if not held_key:
                button(true)
                held_key=true
            launch=f
            trial_id+=1
            if not s.held and not quiet:print("DECLINE launch ",trial_id," ",f," ",g.human.action," airborne ",g.human.airborne," blocking ",g.human.blocking," actor ",s.actor," held ",g.assist.down," strike ",g.assist.strike)
            run_name=g.tactics.rhythm_label(g)
            target=(trial_id-1)%3
            lane=0
            swung=false
            locked=""
            if run_name!="":save_photo("prepare")
        if s.reading(g):
            var label:String=c.wall_label(g)
            if lane==0:
                if label!="":
                    walls[label]=walls.get(label,0)+1
                    reads+=1
                var left:bool=g.human.position.x<0.
                var line:int=1 if left else 3
                lane=2 if label in ["双人并拦","拦网有缝"] else (4-line if label=="封直线" else line)
                if trial_id%4==0:lane=4-line
                if trial_id%5==0:lane=2
                tap([KEY_1,KEY_2,KEY_3][lane-1])
                if film:print("CUE ",Engine.get_process_frames()," read ",trial_id," ",run_name," ",label," lane ",lane)
                check(g.plan.lane==lane,"direction armed in air")
            if label!="" and s.cursor(g)<.36:save_photo("read"+label)
            if eta<.29 and trial_id%5==0 and lane==2:
                tap(KEY_3)
                lane=3
                changes+=1
            if not swung and s.cursor(g)<=[.326,.228,.157][target] and s.choice(g)==target:
                end_hold()
                swung=true
                if s.chosen==target:
                    jumps+=1
                    locked=s.LABELS[target]
                    if film:print("CUE ",Engine.get_process_frames()," release ",trial_id," ",locked," ",lane)
                else:check(false,"meter release")
        return
    end_hold()
    super.drive()

func done()->void:
    end_hold()
    print("Live attempts ",trial_id," timed ",jumps," actual hits ",active_shots," last changes ",changes," defenses ",walls," by choice ",series)
    print("Live outcomes ",learnings)
    check(active_shots>0 and jumps>0,"held input reached a real attack")
    if jumps>=3:check(series.size()>=3,"three choices in the same game")
    if jumps>=6:check(changes>0 and reads>=2,"late direction and cover")
    await super.done()
