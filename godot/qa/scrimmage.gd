extends SceneTree
const Rally=preload("res://rally.gd")
var g:=Rally.new()
var points:=0
var maximum:=0
var contacts:=0
var cap:=15
var quiet:=false
var trail:=""
var totals:={}
var ticks:=0
var mode:="match"
func _initialize()->void:call_deferred("start")
func start()->void:
    var flags:=OS.get_cmdline_user_args()
    if flags.size():cap=int(flags[0])
    if flags.size()>1:mode=flags[1]
    if flags.size()>2:quiet=flags[2]=="quiet"
    root.add_child(g)
    g.setup_world(false,7337)
    g.begin(9,mode,1,true)
    g.goal=cap+6
    var prev:=""
    while points<cap and ticks<cap*3800:
        await physics_frame
        ticks+=1
        for ev in g.events:
            if ev.tag=="touch":
                contacts+=1
                trail+=" %d.%s"%[ev.id,ev.move]
                if not quiet and points<2:print("hit %.3f "%g.clock,ev.move,ev.id," at ",ev.at.snapped(Vector3.ONE*.01)," -> ",ev.v.snapped(Vector3.ONE*.01)," next ",g.cpu.duty,g.cpu.receiver," foot ",g.cpu.stance.snapped(Vector3.ONE*.01))
            if ev.tag=="point":
                points+=1
                maximum=maxi(maximum,g.touch_total)
                print("pt %d "%points,ev.winner," ",ev.reason," ",g.last_floor.snapped(Vector3.ONE*.01),trail)
                trail=""
                totals[ev.reason]=totals.get(ev.reason,0)+1
        g.events.clear()
        if g.phase=="end":break
        if not quiet and points==0 and g.phase=="live" and g.clock-g.last_touch_time<.031:print("observed ",g.ball.linear_velocity," spin ",g.ball.angular_velocity," expected ",g.strike_log[-1].spin)
        if not quiet and points<1 and g.phase in ["toss","live"]:
            var id:int=g.server if g.phase=="toss" else g.cpu.receiver
            if id<0:continue
            var left:float=.743-g.phase_time if g.phase=="toss" else g.cpu.arrival-g.clock
            if left<.16 and left>-.18 and ticks%4==0:
                var p=g.athletes[id]
                var part:int=7 if p.action not in ["dig","set"] else 6
                print("  ",id," ",p.action," ETA %.3f "%left, " rel ",(g.ball.position-p.position).snapped(Vector3.ONE*.01)," to hand ",(g.ball.position-p.joints_now[part]).snapped(Vector3.ONE*.01)," jump ",p.position.y)
    print("summary ",points," points, ",contacts," hits, ",maximum," longest ",g.hit_stats," scores ",g.score," ticks ",ticks," ",totals)
    quit(1 if points<mini(8,cap) or contacts<cap else 0)
