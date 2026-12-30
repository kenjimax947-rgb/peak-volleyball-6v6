extends "res://qa/play.gd"
## -- 9 match 1 714238 quiet long: a real match, one click per first pass,
## no changes to the ball, lineup, scores, runner, clock or set.
## -- snapshots: compare controlled choices in the same zone and verify
## that a single pre-release decision never edits a live trajectory.
var asked:=-1
var flights:={}
var sets:=0
var hits:=0
var called:=0
var tempo:={}
var seen_shapes:={}
var last_flight:=-1
var first_foot:=Vector3.INF
var last_label:=""
var first_time:=.0

func init_flags()->void:
    super.init_flags()
    g.match_length=25 if "long" in OS.get_cmdline_user_args() else 11

func run()->void:
    if "snapshots" not in OS.get_cmdline_user_args():
        await super.run()
        return
    await setup()
    g.begin(9,"match",1,false)
    g.phase="live"
    g.last_team=0
    g.last_kind="dig"
    g.touches=1
    g.cpu.duty="set"
    g.cpu.receiver=1
    g.cpu.arrival=g.clock+1.48
    var b=g.tactics
    b.setter=1
    b.pass_id=g.ball.flight_id
    b.origin=Vector3(.91,2.05,1.42)
    b.pass_quality=.94
    g.human.position=Vector3(-3.1,0,1.2)
    for i in 3:g.zone_player(1,i+2).position=Vector3(i*1.45,0,-.7)
    var choice:={"who":g.active,"route":b.FLAT,"reason":"响应要球","pressure":0.}
    var initial:Vector3=g.ball.position
    var speed:Vector3=g.ball.linear_velocity
    var calls:={}
    var fast:=10.
    var slow:=.0
    var wide:=.0
    var inner:=-10.
    for n in 8:
        b._select(g,choice)
        b._run(g,g.active,b.route)
        var name_id:String=b.rhythm_label(g)
        var at:Vector3=b.target
        check(b.arc[-1].distance_to(at)<.035 and b._foot(at)==g.cpu.routes.feet[g.active],"preview, release and plant agree")
        check(name_id!="","visible call")
        var before:Vector3=g.human.position
        g.human.position.x+=.65
        check(b._window(g)==at and name_id==b.rhythm_label(g),"target never follows attacker")
        g.human.position=before
        b._select(g,choice)
        check(name_id==b.rhythm_label(g) and b.target==at,"preview does not consume history")
        calls[name_id]=true
        fast=minf(fast,b.duration)
        slow=maxf(slow,b.duration)
        wide=minf(wide,b.target.x)
        inner=maxf(inner,b.target.x)
        b.rhythm.commit(g.human)
    print("Fixed wing choices ",calls.keys()," span ",snappedf(inner-wide,.01)," m tempo ",snappedf(fast,.01)," to ",snappedf(slow,.01))
    check(calls.size()>=3 and slow-fast>.47 and inner-wide>1.,"same position allows reach and tempo changes")
    b.rhythm.begin()
    b._select(g,choice)
    var open:Vector3=b.target
    for i in 2:g.zone_player(1,i+2).position=Vector3(-3.64+.13*i,0,-.57)
    b._select(g,choice)
    check(b.target.x>open.x+.82,"inside a double block")
    check(initial==g.ball.position and speed==g.ball.linear_velocity,"call cannot move ball")
    g.paused_play=true
    check(b.rhythm_label(g)=="","hide on pause")
    g.paused_play=false
    g.replaying=true
    check(b.rhythm_label(g)=="","hide on replay")
    g.replaying=false
    g.networked=true
    b._select(g,choice)
    check(b.rhythm.current.is_empty() and b.rhythm_label(g)=="" and b.target==open,"no online changes")
    g.networked=false
    g.autopilot=true
    b._select(g,choice)
    check(b.rhythm.current.is_empty() and b.target==open,"no AI-only changes")
    g.autopilot=false
    choice.route=b.HIGH
    g.human.position=Vector3(7.89,0,1.3)
    g.human.action="dive"
    g.human.swing=.02
    b._select(g,choice)
    check(b.route==b.BACK and b.target.x>2.85 and b.duration>1.,"recover on the near pin after a dive")
    g.phase="dead"
    check(b.rhythm_label(g)=="","clear after point")
    await finish_fixture()

func drive()->void:
    var b=g.tactics
    var id:int=g.ball.flight_id
    if last_flight>=0 and (g.phase!="live" or id!=last_flight):
        var hit:bool=g.last_touch==g.active and g.last_kind in ["spike","tip"] and id!=last_flight
        if hit:
            hits+=1
            check(g.human.zone not in [1,5,6] or g.human.takeoff.z>=3.,"legal takeoff")
        elif report:print("  miss ",g.last_kind," ",g.outcome," #",g.last_touch," ",g.phase)
        last_flight=-1
    if g.approach_pending():
        walk(Vector3.ZERO)
        if asked!=id:
            asked=id
            called+=1
            click()
            first_foot=g.approach_target()
            last_label=b.rhythm_label(g)
            first_time=b.duration
        elif b.waiting(g) and b.hitter==g.active:
            check(first_foot.distance_to(g.approach_target())<.0001,"run-up stays fixed")
            check(b.rhythm_label(g)==last_label,"same pre-release tempo")
        return
    if g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty=="spike":
        walk(Vector3.ZERO)
        if b.in_flight(g) and not flights.has(id):
            sets+=1
            flights[id]=true
            last_flight=id
            var name_id:String=b.rhythm_label(g)
            check(name_id!="","readable set at release")
            check(b.target.distance_to(g.cpu.predicted)<.0001,"actual target equals observed flight")
            check(g.human.zone not in [1,5,6] or g.cpu.stance.z>3.,"legal back-row plant target")
            var area:="back" if g.human.zone in [1,5,6] else "front"
            var data:Dictionary=seen_shapes.get(area,{})
            data[name_id]=data.get(name_id,0)+1
            seen_shapes[area]=data
            var sample:Dictionary=tempo.get(name_id,{"min":10.,"max":0.})
            sample.min=minf(sample.min,b.duration)
            sample.max=maxf(sample.max,b.duration)
            tempo[name_id]=sample
            if report:print("Flight ",sets," ",area," ",name_id," ",snappedf(b.duration,.01)," predicted ",snappedf(first_time,.01)," s @ ",b.target.snappedf(.01)," call ",last_label," pass ",snappedf(b.pass_quality,.01)," gap ",snappedf(b.origin.z,.01)," pressure ",snappedf(b._initial_pressure,.01))
        return
    super.drive()

func done()->void:
    for sample in tempo.values():
        sample.min=snappedf(sample.min,.001)
        sample.max=snappedf(sample.max,.001)
    print("First-pass asks ",called," launched ",sets," hits ",hits," by role ",seen_shapes," durations ",tempo)
    check(sets>0 and hits>=.80*sets,"player can reach the delivery")
    if sets>=8:check(tempo.size()>=2,"actual set rhythm varies under identical one-click controls")
    await super.done()
