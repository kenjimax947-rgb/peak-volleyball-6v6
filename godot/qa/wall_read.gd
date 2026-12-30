extends "res://qa/play.gd"
## A controlled test of identical deliveries, then two complete unmodified
## spike drills with the same hitter and the actual keyboard/controller rules.
var readings:={}
var actual_hits:=0
var pairs:=0
var singles:=0
var point_labels:=0
var last_set:=-1
var first_read:=-1.
var sampled:=false
var played_sets:=0
var net_challenges:=0
var pending_hit:=""
var response:=""
var recorded_hit:=-1.
var recorded_point:=-1
var responses:={}
var losses:={}
var touching:=""
var redirects:=0
var row_attacks:=0
var busiest:=0
var last_change:=-1

func result_note()->void:
    if g.phase=="ready":
        pending_hit=""
        response=""
        return
    if g.last_touch_time!=recorded_hit:
        recorded_hit=g.last_touch_time
        if pending_hit!="":
            response="拦手" if g.last_kind=="block" else "被救" if g.last_kind in ["dig","dive","set"] else "擦身"
            responses[response]=responses.get(response,0)+1
            pending_hit=""
        if g.last_touch==g.active and g.last_kind in ["spike","tip"]:
            var ev:Dictionary=g.strike_log.back()
            var path:Dictionary=Air.outgoing(ev.at,ev.v,ev.spin)
            pending_hit="后排" if ev.at.z>2.5 else "前排"
            response=""
            if "trace" in OS.get_cmdline_user_args():
                print("Hit ",pending_hit," ",touching," to ",path.p.snappedf(.01)," tape ",snappedf(path.clearance,.01)," x ",snappedf(path.net.x,.01)," from ",ev.at.snappedf(.01))
    if g.phase!="dead" or recorded_point==count:return
    recorded_point=count
    if pending_hit!="":
        response="下网" if g.last_was_net and g.winner==1 else "出界" if g.outcome=="出界" else "得分" if g.winner==0 else g.outcome
        responses[response]=responses.get(response,0)+1
        pending_hit=""
    if g.winner==1:
        var cause:String="拦回" if g.last_kind=="block" and g.last_team==1 else "防反失分" if response in ["拦手","被救","擦身"] else (g.outcome if response=="" else response)
        losses[cause]=losses.get(cause,0)+1
    if "trace" in OS.get_cmdline_user_args():
        print("Rally ",g.score," outcome ",g.outcome," first ",response," last ",g.last_kind," team ",g.last_team)

func deliver(at:Vector3,t:float)->Dictionary:
    var start:=Vector3(.96,2.03,1.63)
    var s:=Vector3(-3.5,1.21,.88)
    var v:=Air.pass_speed(start,at,t,s)
    g.phase="live"
    g.last_team=0
    g.last_touch=1
    g.last_kind="set"
    g.touches=2
    g.ball.hold(start)
    g.ball_before=start
    g.ball.launch(v,s)
    g.cpu.set_release=at
    var positions:Array=g.athletes.map(func(p):return p.position)
    var initial:Vector3=g.ball.linear_velocity
    g.cpu.observe(g,v,s,"spike",g.active)
    check(positions==g.athletes.map(func(p):return p.position),"a read never teleports a player")
    check(initial==g.ball.linear_velocity,"a read never changes a set")
    return {"wall":g.cpu.wall.duplicate(),"spots":g.cpu.assignments.duplicate(),"support":g.cpu.support.duplicate()}

func hit_before(drop:Vector3)->void:
    var start:=Vector3(-3.23,3.05,.66)
    var s:=Vector3(-6.,.1,.2)
    var v:=Air.pass_speed(start,drop,.52,s)
    g.phase="live"
    g.last_team=0
    g.last_touch=g.active
    g.last_kind="spike" if drop.z< -3. else "tip"
    g.ball.hold(start)
    g.ball.flight_id+=1
    g.cpu.observe(g,v,s,"dig")

func check_plans()->void:
    const SET=Vector3(-3.13,3.08,.84)
    g.begin(9)
    g.rng.seed=5293
    g.shot_yaw=-.53
    g.shot_pitch=.24
    g.plan.lane=1
    var same:=deliver(SET,1.32)
    check(same.wall.size()==2,"high ball buys the second block")
    g.shot_yaw=.6
    g.shot_pitch=-.31
    g.plan.lane=3
    g.assist.strike="alt"
    check(same==deliver(SET,1.32),"unplayed wrist or lane never changes the read")
    check(g.cpu.wall_label(g)=="","no hint at setter contact")
    var quick:=deliver(SET,.70)
    check(quick.wall.size()==1,"a fast pin beats the closing middle")
    var middle:int=same.wall[1]
    check(quick.support.has(middle) and quick.support[middle].z< -2.,"slow middle peels off to cover")
    var left:=[]
    for x in [-3.32,3.25]:
        g.begin(9)
        for i in 2:hit_before(Vector3(x,Air.R,-5.9))
        var next:=deliver(SET,1.32)
        left.append(next.spots[next.wall[0]].x)
    print("Identical set, near block after straight then angle ",left)
    check(left[1]-left[0]>.53,"repeated line vs angle is a visible choice")
    g.begin(9)
    for i in 2:hit_before(Vector3(-1.28,Air.R,-2.42))
    check(deliver(SET,1.32).wall.size()==1,"short repeats pull back one blocker")
    for flag in ["networked","learning","autopilot","running_lesson"]:
        g.begin(9)
        g.set(flag,true)
        deliver(SET,.7)
        check(g.cpu._wall_read._flight<0 and g.cpu.wall_label(g)=="",flag+" isolated")
        g.set(flag,false)
    g.training_defense=false
    g.begin(9,"spike")
    deliver(SET,1.2)
    check(g.cpu.wall.is_empty() and g.cpu.wall_label(g)=="","no block in empty practice")

func boundaries()->void:
    var total:=0
    var peel:=0
    var spread:=0
    g.begin(9)
    for r in 6:
        g.rotations=[r,r]
        for side in 2:
            g.serving_side=side
            g.lineup()
            for x in [-4.19,-2.66,.0,2.66,4.19]:
                for point in [Vector3(x,2.91,.38),Vector3(x,3.14,.85),Vector3(x,2.84,3.23),Vector3(x,6.51,1.37)]:
                    var read:=deliver(point,1.71 if point.y>4. else .65 if point.z<.6 else 1.23)
                    total+=1
                    check(read.wall.size() in [1,2] and read.spots.size()==read.wall.size(),"one target per blocker")
                    for uid in read.wall:
                        var b=g.athletes[uid]
                        var dest:Vector3=read.spots[uid]
                        check(b.team==1 and b.zone in [2,3,4] and b.shirt_id!=13,"eligible opponent")
                        check(dest.is_finite() and absf(dest.x)<4.38 and dest.z<-.22 and dest.z>-.60 and not read.support.has(uid),"single court assignment")
                    if read.wall.size()==1:
                        peel+=1
                    else:
                        var a:int=read.wall[0]
                        var b:int=read.wall[1]
                        var initial:float=g.athletes[a].position.x-g.athletes[b].position.x
                        var width:float=read.spots[a].x-read.spots[b].x
                        if absf(width)>1.12:spread+=1
                        check(initial*width>=0. and absf(width)>.68,"no crossing or stacking rivals")
    print("Extreme reads ",total," peeled ",peel," split ",spread)
    check(total==240 and peel>0 and spread>0,"reach and angle both matter")

func drill(style:int)->void:
    g.training_defense=true
    g.feed_style=style
    g.rng.seed=710011+style
    g.assist.choose(0)
    g.begin(9,"spike")
    for trial in 8:
        for i in 370:
            if g.phase=="ready":break
            await physics_frame
        check(g.phase=="ready" and g.cpu.wall_label(g)=="","clean start")
        var before:int=g.airborne_hits
        var previous:Array=g.athletes.map(func(p):return p.position)
        var seen:=""
        var sample:=[]
        var reached:=false
        var max_step:=.0
        var first:=-1.
        tap(KEY_E)
        for tick in 1180:
            await physics_frame
            if g.phase=="dead":break
            if g.cpu.receiver!=g.active or g.cpu.duty!="spike":continue
            var time:float=g.cpu.arrival-g.clock
            var label:String=g.cpu.wall_label(g)
            for uid in g.cpu.wall:
                var p=g.athletes[uid]
                check(p.team==1 and p.zone in [2,3,4] and p.shirt_id!=13,"front row only")
                max_step=maxf(max_step,Air.horizontal(p.position-previous[uid]).length())
                previous[uid]=p.position
            if not label.is_empty():
                if first<0.:first=time
                seen=label
                if time>.17:reached=true
            if time<.14 and sample.is_empty():
                for uid in g.cpu.wall:
                    var p=g.athletes[uid]
                    sample.append(Vector2(p.position.x,p.position.z).snappedf(.01))
                if label=="拦网有缝":check(sample.size()==2 and absf(sample[0].x-sample[1].x)>1.1,"physical seam")
                if label=="双人并拦":check(sample.size()==2 and absf(sample[0].x-sample[1].x)<1.15,"closed hands")
                if sample.size()==1:singles+=1
                elif sample.size()==2:pairs+=1
        if g.airborne_hits>before:actual_hits+=1
        if reached:point_labels+=1
        if not seen.is_empty():readings[seen]=readings.get(seen,0)+1
        check(g.phase=="dead" and g.cpu.wall_label(g)=="","release notice at whistle")
        check(max_step<.095,"no discontinuous lateral block motion")
        print("Live #09 style ",style," trial ",trial," ",seen," first=",snappedf(first,.01)," positions ",sample," hit ",g.airborne_hits>before)

func run()->void:
    if "live" in OS.get_cmdline_user_args():
        # -- 9 match 1 714238 quiet live [long]
        g.match_length=25 if "long" in OS.get_cmdline_user_args() else 11
        await super.run()
        return
    await setup()
    check_plans()
    boundaries()
    await drill(0)
    await drill(2)
    print("Blocks ",readings," single ",singles," pairs ",pairs," readable before swing ",point_labels," contacts ",actual_hits)
    check(actual_hits>=13 and point_labels>=12,"actual armed attacks with visible reads")
    check(singles>0 and pairs>0 and readings.size()>=3,"different forms in live play")
    await finish_fixture()

func drive()->void:
    result_note()
    if g.phase=="ready":row_attacks=0
    if g.tactics.waiting(g) and g.tactics.reason=="连续被拦换点" and g.ball.flight_id!=last_change:
        last_change=g.ball.flight_id
        redirects+=1
        check(g.tactics.hitter!=g.active and g.tactics.rhythm.stalled(g,g.tactics),"real returns prompted a new attacker")
        print("New runner ",g.tactics.hitter," after ",row_attacks," calls")
    var c=g.cpu
    if g.phase=="live" and c.receiver==g.active and c.duty=="spike":
        if last_set!=g.ball.flight_id:
            last_set=g.ball.flight_id
            first_read=-1.
            sampled=false
            played_sets+=1
            row_attacks+=1
            busiest=maxi(busiest,row_attacks)
        var label:String=c.wall_label(g)
        if first_read<0. and label!="":first_read=c.arrival-g.clock
        if not sampled and c.arrival-g.clock<.15:
            sampled=true
            var feet:=[]
            for uid in c.wall:
                var p=g.athletes[uid]
                feet.append(Vector2(p.position.x,p.position.z).snappedf(.01))
                if p.airborne and p.blocking and absf(p.position.z)<.68:net_challenges+=1
            if first_read>.17:point_labels+=1
            readings[label]=readings.get(label,0)+1
            touching=label
            if c.wall.size()==1:singles+=1
            if c.wall.size()==2:pairs+=1
            print("Set ",played_sets," first=",snappedf(first_read,.01)," read=",label," to ",c.predicted.snappedf(.01)," feet ",feet)
    else:
        check(c.wall_label(g)=="","stale read during someone else's play")
    super.drive()

func done()->void:
    print("Most sets per rally ",busiest," handoffs ",redirects)
    print("First response to human attack ",responses," final losses ",losses)
    print("Live sets ",played_sets," singles ",singles," pairs ",pairs," readable ",point_labels," at net ",net_challenges," ",readings)
    check(played_sets>0 and net_challenges>0,"a real attack faced an airborne block")
    await super.done()
