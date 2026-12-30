extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script qa/set_trials.gd [-- 10]
## No tactical state, predicted trajectory, motor override or assisted test hook.
## Sample world-space contact points and in-flight heights on physics ticks.
const LABELS=["flat","quick","back","high","pipe"]
const KEYS=[KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]
var wall:="wall" in OS.get_cmdline_user_args()
var first_tempo:=0
var reserves:bool="reserves" in OS.get_cmdline_user_args()

func start_drill()->void:
    if g.phase=="end":g.menu_action("back")
    g.menu_action("mode3")
    if reserves:
        for n in [16,1,14,17,20,6]:g.roster.select(n)
    g.menu_action("shirt1" if reserves else "shirt12")
    if g.set_defense!=wall:g.menu_action("set_defense")
    if not g.assist.enabled:g.menu_action("assist0")
    tap(KEY_ENTER)
    await physics_frame
    check(g.phase=="ready" and g.jersey==(1 if reserves else 12) and g.mode=="set","enter setter drill with selected setter")

func trial(i:int)->Dictionary:
    for frame in 600:
        if g.phase!="dead":break
        await physics_frame
    if g.phase=="end":await start_drill()
    if g.phase!="ready":
        check(false,"cannot start trial, phase="+g.phase)
        return {}
    for frame in 10:await physics_frame
    tap(KEYS[i])
    await physics_frame
    var before:float=g.clock
    click(MOUSE_BUTTON_RIGHT)
    var released:=-1.
    var apex:=0.
    var flight:=0.
    var hand:=Vector3.INF
    var contact:=Vector3.INF
    var foot:=Vector3.INF
    var shirt:=-1
    var attack:=""
    var legal:=false
    var ahead:=-1
    var blocks:int=g.hit_stats.get("block",0)
    var fed:=false
    var prev:float=before
    for frame in 1800:
        await physics_frame
        if g.phase=="live" and not fed:
            fed=true
            check(g.clock-before<.2,"RMB did not feed immediately")
        if g.phase=="live" and g.last_touch_time>prev:
            prev=g.last_touch_time
            if g.last_touch==g.active and g.last_kind=="set" and released<0.:
                released=prev
                hand=g.strike_log.back().at
                apex=hand.y
                if g.cpu.receiver>=0 and g.athletes[g.cpu.receiver].airborne:ahead=g.cpu.receiver
            elif released>0. and g.last_touch!=g.active and g.last_team==0 and g.last_kind in ["spike","tip"] and attack=="":
                var hitter=g.athletes[g.last_touch]
                flight=prev-released
                contact=g.strike_log.back().at
                foot=hitter.takeoff
                shirt=hitter.number()
                attack=g.last_kind
                if i==1 and ahead==g.last_touch and g.strike_log.back().incoming.y>0.:first_tempo+=1
                legal=hitter.airborne and hitter.shirt_id not in [12,13] and (hitter.zone in [2,3,4] or foot.z>=3.)
                if i==4:legal=legal and foot.z>=3. and hitter.zone in [1,5,6]
        if released>0. and attack=="":apex=maxf(apex,g.ball.position.y)
        if g.phase in ["dead","end"]:break
    var lane:=false
    if attack!="":
        match i:
            0,3:lane=contact.x< -2.25 and contact.z<2.3
            1:lane=absf(contact.x)<2. and contact.z<2.3
            2:lane=contact.x>1.85 and contact.x>hand.x and contact.z<2.3
            4:lane=absf(contact.x)<2. and contact.z>2.1
    var landed:bool=g.phase=="dead" and g.last_floor.is_finite()
    var blocked:bool=g.hit_stats.get("block",0)>blocks
    var ok:bool=lane and legal and (landed or wall and blocked) and flight>.12 and contact.y>2.43
    if not ok:print("terminal touch ",g.last_kind," player ",g.last_touch," net=",g.last_was_net," floor=",g.last_floor)
    if attack!="":check(g.success_this_point,"real teammate attack counts as a connection")
    return {"ok":ok,"blocked":blocked,"score":g.winner==0,"set":released>0.,"hit":attack!="","flight":flight,"apex":apex,
        "log":"%s from=%s t=%.3f peak=%.2f #%d %s at=%s takeoff=%s legal=%s floor=%s %s"%[
        LABELS[i],hand.snappedf(.01),flight,apex,shirt,attack,contact.snappedf(.01),foot.snappedf(.01),legal,g.last_floor.snappedf(.01),g.outcome]}

func run()->void:
    await setup()
    var args:=OS.get_cmdline_user_args()
    var rounds:=clampi(int(args[0]),1,100) if args.size() else 1
    var only_pipe:bool="pipe" in args
    await start_drill()
    var stats:Array=[]
    for i in 5:stats.append({"sets":0,"hits":0,"ok":0,"flight":0.,"peak":0.,"blocked":0,"scores":0})
    for n in rounds:
        for i in ([4] if only_pipe else range(5)):
            var r:Dictionary=await trial(i)
            if r.is_empty():
                done()
                return
            var s:Dictionary=stats[i]
            if r["set"]:s.sets+=1
            if r.hit:s.hits+=1
            if r.blocked:s.blocked+=1
            if r.score:s.scores+=1
            if r.ok:
                s.ok+=1
                s.flight+=r.flight
                s.peak+=r.apex
            if n==0 or not r.ok or only_pipe:print("trial ",n+1," ",r.log)
            if only_pipe:
                for k in range(g.strike_log.size()-1,-1,-1):
                    var hit:Dictionary=g.strike_log[k]
                    if hit.move!="spike":continue
                    var proj:Dictionary=g.Air.outgoing(hit.at,hit.v,hit.spin)
                    print("pipe ",hit.v.snappedf(.01)," clear=",snapped(proj.clearance,.01)," aim=",proj.p.snappedf(.01)," last=",g.last_kind," score=",g.winner)
                    break
    if only_pipe:
        done()
        return
    var total_blocks:=0
    for i in 5:
        var s:Dictionary=stats[i]
        total_blocks+=s.blocked
        s.flight/=maxi(1,s.ok)
        s.peak/=maxi(1,s.ok)
        print("%s runs=%d set=%d attacked=%d valid=%d flight=%.3f peak=%.2f blocks=%d won=%d"%[LABELS[i],rounds,s.sets,s.hits,s.ok,s.flight,s.peak,s.blocked,s.scores])
        if i==4 and not wall and rounds>=5:check(s.scores>=ceili(.7*rounds),"pipe clears net and stays in court")
        check(s.ok>=ceili(.8*rounds),LABELS[i]+" expected legal team attack in selected lane and actual landing")
    print("Already airborne at release and hit on rise ",first_tempo,"/",rounds,"; real blocks ",total_blocks)
    check(first_tempo>=ceili(.80*rounds),"first tempo must jump before release")
    if wall and rounds>=3:check(total_blocks>=1,"practice wall really touches the ball")
    if not wall:check(total_blocks==0,"no hidden blockers")
    check(stats[0].flight+.20<stats[3].flight and stats[0].peak+.30<stats[3].peak,"flat should travel faster and lower than high")
    check(stats[1].flight<stats[0].flight and stats[1].flight<.72,"quick should arrive first")
    done()
