extends SceneTree
## Full Jolt rallies. No action, lineup, clock, stance or ball is overridden.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g:=Rally.new()
var failures:=0
var live_runs:=0
var recent:=-1
var connected:=0
var sets:=0
var spoken:=0
var called:=0
var interrupted:=0
var pending_name:=-1
var named_at:=.0
var feints:=0
var moved:=0
var defenders:=0
var changed:=0
var freq:=[{},{}]
var legal:=0
var scores:=0
var run_start:=Vector3.INF
var runner:=-1
var attack:=-1
var call_id:=-1
var last_voice:=-1
var last_phrase:=-1
var last_switch:=-1

func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
    if not ok:
        failures+=1
        if failures<18:print("FAIL ",msg)

func monitor()->void:
    var b=g.tactics
    var card:Dictionary=b.call_hud(g)
    if b.waiting(g):
        check(card.is_empty()==(b.team!=0),"opponent call visible")
        if b.pass_id!=recent:
            recent=b.pass_id
            live_runs+=1
            if b.team==0:
                called+=1
                pending_name=recent
                named_at=g.clock
            runner=b.hitter
            run_start=g.athletes[runner].position
        if b.changed and last_switch!=recent:
            last_switch=recent
            changed+=1
        check(b.setter==g.cpu.receiver and b.team==g.last_team,"wrong setter")
        check(b.hitter!=b.setter and g.athletes[b.hitter].team==b.team,"wrong side")
        check(g.cpu.routes.feet.has(b.hitter) and b.runners.has(b.hitter),"no approach")
        check(g.cpu.routes.feet[b.hitter].distance_to(b._foot(b.target))<.001,"target wandered")
    for e in g.events:
        if e.tag=="play_call":
            check(e.setter<6 and e.route>=1 and e.route<=5,"spoke opposing or invalid line")
            check(last_voice!=b.pass_id or last_phrase!=e.route,"duplicate announcement")
            last_voice=b.pass_id
            last_phrase=e.route
            if b.pass_id==pending_name:pending_name=-1
            spoken+=1
        if e.tag=="point":
            scores+=1
            attack=-1
            check(card.is_empty(),"stale point call")
        if e.tag!="touch":continue
        if e.move=="block":defenders+=1
        if attack>=0 and e.id==attack and e.move in ["spike","tip"]:
            connected+=1
            var hitter=g.athletes[e.id]
            check(hitter.airborne and hitter.shirt_id<12,"non-attacker")
            if hitter.zone in [2,3,4] or hitter.takeoff.z*hitter.side>=3.:legal+=1
        attack=-1
        if e.move=="set" and b.in_flight(g):
            check(b.setter==e.id and g.cpu.receiver==b.hitter and b.used==b.route,"wrong delivery")
            check(b.pass_id==recent and b.used>0,"no advance call")
            if b.team==0:check(last_voice==b.pass_id and last_phrase==b.used,"spoken route != set")
            sets+=1
            attack=b.hitter
            if runner==b.hitter and run_start.distance_to(g.athletes[runner].position)>.36:moved+=1
            if b._decoy_jumped:feints+=1
            var counts:Dictionary=freq[b.team]
            counts[b.used]=int(counts.get(b.used,0))+1
    # An emergency save can ricochet off another body before the 140 ms
    # voice debounce ends. There is no longer a set to call in that case.
    if pending_name>=0 and not b.waiting(g):
        var deflected:bool=g.last_kind=="body" and g.last_touch_time>=named_at and g.clock-named_at<=.14
        check(deflected,"missed a valid home call")
        if deflected:interrupted+=1
        pending_name=-1
    g.events.clear()

func run()->void:
    var args:=OS.get_cmdline_user_args()
    var aim:=int(args[0]) if not args.is_empty() else 36
    root.add_child(g)
    g.setup_world(false,int(args[1]) if args.size()>1 else 714238)
    g.begin(9,"match",1,true)
    g.goal=aim+1
    for tick in aim*4500:
        await physics_frame
        monitor()
        if scores>=aim:break
    print("Live rallies ",scores," initial plans ",live_runs," changed ",changed," spoken ",spoken," on ",called," home possessions. Runs ",moved," decoy jumps ",feints)
    print("Calls per team ",freq," actual sets ",sets," hits ",connected," legal ",legal," blocks ",defenders," score ",g.score)
    check(scores==aim and live_runs>=aim and sets>0 and moved>0,"complete rallies with actual approaches")
    print("Early body deflections before a call ",interrupted)
    check(pending_name<0 and spoken>=called-interrupted and spoken<=(called-interrupted)*2,"bounded speech")
    check(connected>=.77*sets and legal==connected,"legal attack rate")
    if aim>=24:check(feints>0 and freq[0].size()>=3 and freq[1].size()>=3,"variation and cover")
    print("Failures: ",failures)
    quit(int(failures>0))
