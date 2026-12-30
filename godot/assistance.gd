extends RefCounted
## The assisted controller can queue the same jump and arm commands as a
## human. Approaches, braking and passing steps use the WASD motor. The helper
## never writes positions, velocities, impulses or scores.
const Timing=preload("res://strike_timing.gd")
var swing=preload("res://swing_choice.gd").new()
enum Style { AUTO, NORMAL, MANUAL }
const LABELS=["一键击球","辅助跑位","手动操作"]
var style:=Style.AUTO
var enabled:bool:
    get:return style==Style.AUTO
var normal:bool:
    get:return style==Style.NORMAL
var identity:=-1
var jump_queued:=false
var strike:=""
var hold_start:=-1.
var neutral_set:=false
var block_queued:=false
var down:=false
var buffer_until:=-1.
var stepped:=false
var performed:=false
var needs_run:=false
# Keep a tap through the setter's release, but never past the next flight.
var run_style:=""
var run_until:=-1.
var run_flight:=-1
var running:=false
const ATTACK_INPUTS=["main","jump","power","cut","alt"]

func label()->String:
    return LABELS[style]

func choose(value:int)->void:
    if value not in [Style.AUTO,Style.NORMAL,Style.MANUAL]:return
    clear()
    style=value

func restore(c:ConfigFile)->void:
    var choice=c.get_value("play","control_style",-1)
    if typeof(choice)==TYPE_INT and choice>=0 and choice<LABELS.size():
        choose(choice)
    else:
        choose(Style.AUTO if c.get_value("play","assist",true) else Style.MANUAL)

func save_into(c:ConfigFile)->void:
    c.set_value("play","control_style",style)
    c.set_value("play","assist",enabled)

func timing_hint(g)->String:
    if g.cpu.receiver!=g.active or g.cpu.duty!="spike":return "看球挥臂"
    var lead:float=g.cpu.arrival-g.clock
    if lead>Timing.OPEN:return "准备挥臂"
    if lead<Timing.CLOSE:return "球已落低"
    return Timing.window(lead)

func clear(all_inputs:bool=true)->void:
    if all_inputs:
        swing.clear()
        down=false
        hold_start=-1.
        buffer_until=-1.
        cancel_run()
    stepped=false
    performed=false
    needs_run=false
    identity=-1
    jump_queued=false
    strike=""
    block_queued=false
    neutral_set=false

func cancel_run()->void:
    run_style=""
    run_until=-1.
    run_flight=-1
    running=false

func _call_run(g,code:String)->bool:
    if run_style=="":
        run_until=g.clock+(1.55 if g.mode=="spike" else 2.8)
        run_flight=g.ball.flight_id
    if code!="jump" or run_style=="":run_style="main" if code=="jump" else code
    if g.mode=="match":
        if not g.pass_call:g.command("call")
    else:
        # For a close lane the setter can release right now. On a long
        # change of wings first let the requested runner take a few steps.
        _release_set(g)
    return true

func _release_set(g)->void:
    var to:Vector3=g.approach_target()-g.human.position
    to.y=.0
    var safe:float=clampf((g.cpu.routes.drill_time-.643)*g.human.run_pace(),.76,2.76)
    if to.length()>safe and g.clock<run_until-.12:return
    if g.command("main"):prepare(g)

func _steering_away(input:Vector3,toward:Vector3)->bool:
    # Match the player's intended lane when they run across or away from a
    # target, including the last few centimetres. Ignore small stick drift.
    return input.length_squared()>.04 and input.normalized().dot(toward)<.25

func _guide(g,step:Vector3)->void:
    g.human.guided_step=true
    g.manual_dir=step

func _approach(g,spot:Vector3,runway:float=-1.)->void:
    var p=g.human
    if p.airborne or p.prep>=0. or not spot.is_finite():return
    var dir:=Vector3(spot.x-p.position.x,0,spot.z-p.position.z)
    var d:=dir.length()
    dir=dir.normalized()
    if _steering_away(g.manual_dir,dir):
        needs_run=true
        return
    var pace:float=p.run_pace()
    var speed:=minf(12.*d,sqrt(55.*d))
    if runway>=.0:
        # Carry a final step into the jump instead of arriving at the
        # marker early and stopping. The last 9 cm per m/s are travelled
        # during the plant and take-off. All motion uses the normal motor.
        var travel:=clampf(runway,.0,.37)
        speed=minf(speed,d/(travel+.094))
    _guide(g,dir*minf(1.,speed/pace))
    running=d>.19
    needs_run=false

func relevant(g)->bool:
    return enabled and not (g.learning and g.tutorial.index!=6) and g.phase=="live" and g.cpu.receiver==g.active and g.cpu.arrival>=g.clock-.11

func prepare(g)->void:
    if identity!=g.ball.flight_id:
        clear(false)
        identity=g.ball.flight_id

func release(g=null,device:String="")->void:
    if g!=null and swing.held and swing.source!="" and device!=swing.source:return
    swing.release(g,device)
    down=false
    hold_start=-1.

func press(g,code:String,device:String="")->bool:
    if not g.learning and g.mode=="set" and g.phase=="ready" and code=="alt":
        if not g.command("main"):return false
        if enabled:
            prepare(g)
            strike="alt"
        return true
    if not enabled or (g.learning and g.tutorial.index!=6):return g.command(code)
    if not g.learning and not g.networked and code in ATTACK_INPUTS:swing.press(g,code,device)
    if code=="main" and not g.serving() and g.phase in ["ready","toss","live"]:
        if not down:hold_start=g.clock
        down=true
        if g.phase!="live" and g.mode in ["receive","dive","rush","match"]:
            buffer_until=g.clock+2.35
            return true
    if not g.learning and code in ATTACK_INPUTS and g.approach_pending():
        return _call_run(g,code)
    if g.phase=="ready" and g.mode in ["spike","set"] and code=="main":
        var ok:bool=g.command(code)
        if ok:prepare(g)
        return ok
    if code=="block" and (g.human.airborne or g.human.prep>=0.):return false
    if code=="block" and g.mode=="block" and g.phase=="ready":
        if not g.command("main"):return false
    if g.phase!="live":return g.command(code)
    prepare(g)
    if code=="block" and g.active in g.cpu.wall and g.cpu.wall_at>g.clock and not g.human.blocking:
        if not block_queued:g.cpu.call_block(g)
        block_queued=true
        return true
    if code=="main" and g.mode=="match" and g.approach_pending():
        if not g.pass_call:g.command("call")
        return true
    if not relevant(g):return g.command(code)
    if g.cpu.duty=="spike":
        if performed and code in ATTACK_INPUTS:return true
        if code=="jump":
            if not g.human.airborne and g.human.prep<0.:jump_queued=true
            if strike=="" and not g.learning:strike="main"
            return true
        if code in ["main","alt","power","cut"]:
            if not g.human.airborne and g.human.prep<0.:jump_queued=true
            # A new choice just after release takes priority over the
            # original call, even if it predates the next physics tick.
            if run_style!="":cancel_run()
            strike=code
            return true
    if g.cpu.duty in ["dig","set","dive"] and code in ["main","alt","dive"]:
        strike=code
        return true
    return g.command(code)

func _normal_step(g)->void:
    # No input queue, jumping, aiming or swinging here. A player's own
    # movement takes priority until they let go of the keys or stick.
    var p=g.human
    needs_run=false
    if g.autopilot or g.serving() or p.airborne or p.prep>=0. or p.action!="":return
    if g.learning and not g.running_lesson:return
    var target:=Vector3.INF
    if g.approach_pending():
        target=g.approach_target()
    elif g.phase=="live":
        if g.active in g.cpu.wall and g.cpu.wall_at>g.clock and g.cpu.assignments.has(g.active):
            target=g.cpu.assignments[g.active]
        elif g.cpu.receiver==g.active and g.cpu.arrival>=g.clock-.075 and (g.last_touch!=g.active or g.last_kind=="block"):
            target=g.cpu.stance
    if not target.is_finite():return
    if not g.manual_dir.is_zero_approx():
        needs_run=true
        return
    _approach(g,target)

func tick(g)->void:
    swing.track(g)
    g.human.guided_step=false
    g.platform_align=false
    g.hold_auto_feed=false
    running=false
    # Give an assisted setter the same release as the other off-ball
    # runners. Never steer a primary passer, an emergency receiver, a
    # manually moving player or a player waiting for service contact.
    if (normal or enabled) and g.mode=="match" and not (g.learning or g.networked or g.autopilot):
        if g.phase=="live" and g.last_kind=="serve" and g.last_team==1 and g.cpu.receiver!=g.active:
            if g.manual_dir.is_zero_approx() and g.human.free_to_act() and not g.reception.passes(g.human) and g.cpu.support.has(g.active):
                _approach(g,g.cpu.support[g.active])
    if normal:
        _normal_step(g)
        return
    if enabled and not g.learning and g.phase=="ready" and g.mode=="set" and down:
        g.command("main")
    if enabled and not g.learning and g.phase=="ready" and g.mode=="spike" and run_style!="":
        _approach(g,g.approach_target())
        _release_set(g)
        if g.phase=="ready":
            g.hold_auto_feed=true
            return
    if enabled and g.running_lesson and g.phase=="ready":
        close_step(g,g.approach_target(),.53)
    if not enabled or (g.learning and g.tutorial.index!=6) or g.phase!="live":
        # Let beginners keep the mouse button down across defensive feeds.
        var between_feeds:bool=g.phase=="dead" and g.mode in ["receive","dive","rush","set"]
        clear(not between_feeds and g.phase not in ["ready","toss"])
        return
    prepare(g)
    var p=g.human
    if not g.learning and run_style!="":
        if g.approach_pending() and g.clock<=run_until and run_flight==g.ball.flight_id:
            _approach(g,swing.entry(g))
            return
        if relevant(g) and g.cpu.duty=="spike" and g.clock<=run_until+.17:
            strike=run_style
            jump_queued=true
        cancel_run()
    if p.action=="set" and g.tactics.flying(g) and g.tactics.used!=0 and p.swing<.176:
        g.platform_align=true
    if p.blocking:
        g.platform_align=true
        p.facing=.0 if p.team==0 else PI
        return
    if block_queued and g.active in g.cpu.wall:
        _cover_block(g)
        return
    # Keep the transferred runner's approach alive for the current play.
    # A switch by itself never queues a swing, jump, dig or overhead pass.
    if g.mode=="match" and not g.learning and g.control.guiding(g) and not jump_queued and strike=="" and not performed:
        _normal_step(g)
    if not relevant(g) or (g.last_touch==g.active and g.last_kind!="block"):return
    var eta:float=g.cpu.arrival-g.clock
    if g.cpu.duty in ["dig","dive","set"] and (down or buffer_until>g.clock) and not performed:
        if strike=="":strike="main"
        buffer_until=-1.
    if g.cpu.duty in ["dig","dive","set"] and (strike!="" or performed):
        settle(g)
    if performed:return
    if g.cpu.duty=="spike":
        # A held button survives the setter's touch, even if it was pressed
        # while the first pass was still in flight. One command per flight.
        if down and hold_start>=0. and g.clock-hold_start>=.115 and strike=="":
            if not p.airborne and p.prep<0.:jump_queued=true
            strike="main"
        var plant:float=swing.plant_lead(g)
        if jump_queued and p.prep<0. and not p.airborne:
            if g.learning:close_step(g,g.cpu.stance,.59 if g.difficulty==0 else .48)
            elif g.networked:_approach(g,g.cpu.stance)
            else:_approach(g,g.cpu.stance,maxf(.0,eta-plant))
        if not neutral_set and not p.airborne:
            # Start the wrist at a comfortable angle for this approach.
            # After take-off every change belongs to the player's mouse.
            var depth:float=p.position.z*p.side
            if not g.learning and jump_queued and g.follow_ball:
                # A small mouse movement while watching the setter must not
                # aim the attack at the sideline. Preserve plausible manual
                # aim and leave the mouse entirely free after takeoff.
                var center:=atan2(g.cpu.stance.x+.25*p.side,g.cpu.stance.z+7.05*p.side)
                var diff:=angle_difference(g.shot_yaw,center)
                var free:bool=g.mode=="match" and not (g.learning or g.networked or g.autopilot)
                if free and g.plan.has_aim(g):
                    pass
                elif free and eta<plant+.001 and strike=="main" and g.mouse_idle>.78:
                    g.shot_yaw=g.plan.open_look(g,center)
                elif (g.mode=="match" and g.mouse_idle>.78) or absf(diff)>.57:
                    g.shot_yaw=center
                if g.cpu.stance.z*p.side<1.32 and g.mouse_idle>.78 and strike=="power" and not (free and g.plan.has_aim(g)):
                    # A high ball on the pin starts down the line. The
                    # short set doesn't need a sweeping turn towards centre.
                    g.shot_yaw=atan2(g.cpu.stance.x+.25*p.side,g.cpu.stance.z+25.*p.side)
            g.shot_pitch=clampf(-.16+.066*minf(2.2,depth-1.)+.035*maxf(.0,depth-3.2),-.18,.206)
            if strike=="power" and not g.learning:
                g.shot_pitch+=.013*smoothstep(3.46,3.93,depth)
                if g.networked:
                    # From a boosted high set, the wrist fold can otherwise
                    # drive the ball straight into the top cord. Open the
                    # neutral aim only before takeoff. Mouse input stays free.
                    var high_set:=smoothstep(4.15,7.45,g.cpu.predicted.y)
                    var tight:=1.-smoothstep(.94,1.56,absf(g.cpu.predicted.z))
                    g.shot_pitch+=.18*high_set*tight
            if g.mode=="match" and not g.networked and not g.learning:
                var pipe:=smoothstep(2.15,3.48,depth)
                if strike=="alt":g.shot_pitch=lerpf(g.shot_pitch,.36,pipe)
                else:g.shot_pitch+=pipe*(.024 if strike=="power" else .021)
            neutral_set=eta<plant+.001
        if jump_queued and eta<=plant:
            if p.airborne or p.prep>=0. or g.command("jump"):jump_queued=false
        if strike!="" and (p.airborne or p.prep>=0.) and eta<=swing.lead(g,strike):
            if g.command(swing.style(g,strike)):
                swing.committed=true
                strike=""
                performed=true
    elif strike!="":
        var act:String={"dig":"main","set":"alt","dive":"dive"}[g.cpu.duty]
        if strike=="dive":act="dive"
        var lead:float={"main":.114,"alt":.121,"dive":.238}[act]
        if eta<=lead:
            if g.command(act):
                performed=true
                strike=""

func _cover_block(g)->void:
    # Commit to the lane read at the set, not to a moving ball. Take the
    # last lateral step before leaving the floor. Opposite WASD wins.
    var p=g.human
    if p.airborne or p.prep>=0.:
        block_queued=false
        return
    var spot:Vector3=g.cpu.assignments[g.active]
    var gap:=Vector3(spot.x-p.position.x,.0,spot.z-p.position.z).length()
    _approach(g,spot)
    p.facing=.0 if p.team==0 else PI
    g.platform_align=true
    var lead:float=g.cpu.block_lead(p)-clampf((gap-.105)*.238,.0,.139)
    if g.cpu.wall_at-g.clock<=lead:
        block_queued=false
        g.command("block")

func close_step(g,spot:Vector3,radius:float)->void:
    # Brake the last half step only. The hitter must cover the approach,
    # including the entire distance if manual timing is selected.
    var p=g.human
    if p.airborne or p.prep>=0. or not spot.is_finite():return
    var diff:=Vector3(spot.x-p.position.x,0,spot.z-p.position.z)
    var gap:=diff.length()
    needs_run=gap>radius
    if needs_run or _steering_away(g.manual_dir,diff.normalized()):return
    var pace:float=p.run_pace()
    # A last recovery step leaves the remaining few centimetres for the
    # shoulder. Full beginner guidance is retained in the running lesson.
    var step:=maxf(.0,gap-(.0 if g.learning else .066 if g.difficulty==0 else .108))
    _guide(g,diff.normalized()*minf(1.,minf(10.9*step,sqrt(56.*step))/pace))

func settle(g)->void:
    var p=g.human
    if p.airborne or p.action=="dive":return
    var angle:=.0 if p.team==0 else PI
    if g.cpu.duty=="set" and g.tactics.incoming(g) and g.tactics.pass_id==g.ball.flight_id:
        # Square up to the left pin for both front and back sets. Put the
        # feet underneath the same projected pass, rotating the hand offset.
        if g.tactics.route!=0:angle+=1.252
        g.cpu.stance=Vector3(g.cpu.predicted.x+sin(angle)*.267,0,g.cpu.predicted.z+cos(angle)*.267)
    var dr:Vector3=g.cpu.stance-p.position
    dr.y=0.
    var dist:=dr.length()
    var limit:=2.28 if g.mode in ["receive","set","dive"] else 1.72
    if g.cpu.duty=="set" and g.mode=="match" and g.human.shirt_id in [1,7]:
        limit=maxf(limit,(g.cpu.arrival-g.clock)*p.run_pace()+.34)
    if g.difficulty==0:limit+=.42
    if g.cpu.duty=="dive":limit+=.23+1.4*(p.dive_scale-1.)
    needs_run=dist>limit
    if needs_run:return
    var dir:=dr.normalized()
    if _steering_away(g.manual_dir,dir):return
    g.platform_align=true
    stepped=true
    var pace:float=p.run_pace()
    _guide(g,dir*minf(1.,minf(12.6*dist,sqrt(55.*dist))/pace))
    if g.cpu.duty=="dive":
        var toward:Vector3=g.cpu.predicted-p.position
        p.facing=atan2(-toward.x,-toward.z)
    else:
        p.facing=angle
