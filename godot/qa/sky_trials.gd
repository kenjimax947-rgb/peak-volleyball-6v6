extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script qa/sky_trials.gd [-- solo flat quick back high pipe seed=9417]
## A/B trials with identical feeds. No trajectory, motor or contact overrides.
## Only the actual hitter observed in the control rally gets the jump points.
const ROUTES=["solo","flat","quick","back","high","pipe"]
const KEYS=[KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]
var feed_seed:=9417

func allocate(shirt:int,level:int)->void:
    for n in g.growth.SHIRTS:train_to(n,2,level if n==shirt else 0)

func trial(route:int,shirt:int,level:int)->Dictionary:
    var solo:=route==0
    var tag:String="%s #%d Lv%d"%[ROUTES[route],shirt,level]
    if g.phase!="menu":
        if g.phase!="end":tap(KEY_ESCAPE)
        g.menu_action("back")
    allocate(shirt,level)
    g.menu_action("mode1" if solo else "mode3")
    g.menu_action("shirt9" if solo else "shirt12")
    g.menu_action("assist0")
    if g.set_defense:g.menu_action("set_defense")
    if g.training_defense:g.menu_action("defense")
    g.rng.seed=feed_seed
    tap(KEY_ENTER)
    for tick in 15:await physics_frame
    check(g.phase=="ready" and g.jersey==(9 if solo else 12),tag+" lineup")
    if solo:button(true)
    else:
        tap(KEYS[route])
        await physics_frame
        click(MOUSE_BUTTON_RIGHT)
    var peaks:={}
    var previous:={}
    var jumps:={}
    var max_step:={}
    var release:=-1.
    var hand:=Vector3.ZERO
    var peak_ball:=.0
    var at:=Vector3.ZERO
    var foot:=.0
    var hitter:=-1
    var flight:=.0
    var jump_at:=.0
    var spike:=""
    var incoming:=.0
    var crossed:=false
    var legal:=false
    for tick in 2300:
        await physics_frame
        for p in g.athletes:
            if p.team!=0 or not p.visible:continue
            var number:int=p.number()
            var y:float=p.position.y
            peaks[number]=maxf(peaks.get(number,0.),y)
            max_step[number]=maxf(max_step.get(number,0.),y-previous.get(number,y))
            previous[number]=y
            if p.airborne and not jumps.has(number):jumps[number]=g.clock
        if release<0. and g.last_kind=="set" and g.last_team==0 and g.last_touch==(g.server if solo else g.active):
            release=g.last_touch_time
            hand=g.ball.position if solo else g.strike_log.back().at
        if release>=0. and hitter<0.:
            peak_ball=maxf(peak_ball,g.ball.position.y)
            if g.last_team==0 and g.last_kind in ["spike","tip"]:
                var p=g.athletes[g.last_touch]
                hitter=p.number()
                at=g.strike_log.back().at
                incoming=g.strike_log.back().incoming.y
                foot=p.position.y
                spike=g.last_kind
                flight=g.last_touch_time-release
                jump_at=jumps.get(hitter,g.clock)-release
                legal=p.airborne and (p.zone in [2,3,4] or p.takeoff.z>=3.) and (solo or g.tactics.completed)
        if hitter>=0 and g.ball.position.z<-.1:crossed=true
        if g.phase in ["dead","end"]:break
    if solo:button(false)
    var peak:float=peaks.get(hitter,0.)
    print("%s release=%.3f hitter=#%d %s feet=%.3f at_hit=%.3f ball_peak=%.3f contact=%s jump_after=%.3f flight=%.3f incoming_y=%.2f floor=%s %s"%[
        tag,release,hitter,spike,peak,foot,peak_ball,at.snappedf(.01),jump_at,flight,incoming,g.last_floor.snappedf(.01),g.outcome])
    if hitter<0:print("  last=",g.last_kind," peaks=",peaks," jumps=",jumps)
    check(release>=0. and hand.y>1.5 and hand.y<2.6,tag+" ordinary set release")
    check(hitter>0 and spike=="spike" and legal and flight>.12,tag+" legal airborne spike")
    check(crossed and g.last_floor.is_finite(),tag+" crossed the net and reached the floor")
    if route in [0,1,4]:check(hitter==9,tag+" outside hitter #9")
    if route in [1,4]:check(at.x< -2.25 and at.z<2.3,tag+" left pin")
    if route==2:check(hitter==3 and jump_at<0. and incoming>0.,tag+" first tempo #3")
    if route==3:check(at.x>1.85 and at.x>hand.x,tag+" behind setter")
    if route==5:check(at.z>2.1,tag+" pipe")
    if hitter>0:
        var trained:int=level if hitter==shirt else 0
        check(max_step[hitter]<.12,tag+" continuous vertical movement")
        check(at.y-foot>1.75 and at.y-foot<2.52,tag+" contact near actual overhead reach")
        if trained==0:check(peak>.60 and peak<1.1 and at.y<3.5,tag+" ordinary jump")
        if trained==110:check(peak>2.85 and peak<3.25 and at.y>4.75,tag+" three-metre jump")
        if trained==160:check(peak>3.85 and peak<4.25 and at.y>5.65,tag+" four-metre jump")
        if trained==240:check(peak>4.45 and peak<5.20 and at.y>6.25,tag+" continued jump growth")
    return {"hitter":hitter,"peak":peak,"contact":at.y,"ball":peak_ball,"flight":flight}

func run()->void:
    await setup()
    var selected:=[]
    var sweep:bool="sweep" in OS.get_cmdline_user_args()
    for arg in OS.get_cmdline_user_args():
        if arg=="sweep":continue
        if arg.begins_with("seed="):feed_seed=int(arg.trim_prefix("seed="))
        elif arg in ROUTES:selected.append(ROUTES.find(arg))
        else:check(false,"unknown argument "+arg)
    if selected.is_empty():selected=range(ROUTES.size())
    var top:={}
    for route in selected:
        var base:=await trial(route,0,0)
        if base.hitter<0:continue
        if sweep:
            var prior:=base
            for lv in [1,2,3,6,15,21,41,75,110,135,160,175,240,500,1000,10000]:
                var shot:=await trial(route,base.hitter,lv)
                var tag:String="%s Lv%d"%[ROUTES[route],lv]
                check(shot.hitter==base.hitter,tag+" target retained")
                check(shot.peak>prior.peak-.005 and shot.contact>prior.contact-.04,tag+" incremental jump")
                check(absf(shot.peak-base.peak-g.growth.jump_bonus(lv))<.17,tag+" linear then continuous diminishing benefits")
                prior=shot
            continue
        if route in [1,2]:
            # A setter's jump or another attacker's jump must not raise this set.
            var other:=await trial(route,12 if route==1 else 9,240)
            check(other.hitter==base.hitter and absf(other.contact-base.contact)<.18 and absf(other.ball-base.ball)<.18,ROUTES[route]+" no stat leakage")
        var previous:=base
        for level in [110,160,240]:
            var current:=await trial(route,base.hitter,level)
            var tag:String="%s Lv%d"%[ROUTES[route],level]
            check(base.hitter==current.hitter,tag+" same runner")
            var gain:float=current.peak-previous.peak
            if level==240:
                check(gain>.38 and gain<1.45,tag+" continued growth at a lower rate")
            else:
                check(absf(current.peak-base.peak-.02*level)<.17,tag+" two centimetres per point")
            check(current.contact>previous.contact+.30,tag+" higher real contact")
            check(current.ball>previous.ball+.25,tag+" higher delivery")
            check(current.flight>previous.flight+.02,tag+" more lead time")
            previous=current
        top[route]=previous
    if top.has(1) and top.has(4):
        check(top[1].flight+.2<top[4].flight and top[1].ball+.25<top[4].ball,"flat distinct from high at Lv240")
    done()
