extends RefCounted
## Transferring input never changes the teamsheet, contact window, bodies,
## or trajectory. Only a deliberate player input invokes take().
var captain:=-1
var follow_flight:=-1

func begin(number:int)->void:
    captain=number
    follow_flight=-1

func enabled(g)->bool:
    return g.mode=="match" and g.phase in ["ready","toss","live","dead"] and not (g.autopilot or g.learning or g.replaying)

func _home(g,id:int)->bool:
    return id>=0 and id<6 and g.athletes[id].visible and g.athletes[id].team==0

func _passer(g)->int:
    # During the whistle the outgoing server still wears the middle's
    # shirt. Target the SLOT which will receive, including while L rests.
    if g.serving_side!=0:return g.reception.back_middle(g.rotations[0])
    for p in g.cpu.players(g,0):
        if p.shirt_id==12 and p.zone in [1,5,6]:return p.uid
    return g.zone_player(0,6).uid

# The suggestion only uses the same live assignments shown by the game.
# It is computed on demand, never from future shot coordinates.
func _pick(g)->Vector2i:
    if not enabled(g):return Vector2i(-1,0)
    var cpu=g.cpu
    if g.phase=="live":
        if _home(g,cpu.receiver) and cpu.arrival>g.clock-.045:
            if cpu.duty=="set" and g.tactics.waiting(g) and _home(g,g.tactics.hitter):
                # Take the called runner before the setter releases the ball.
                if g.active!=g.tactics.hitter:return Vector2i(g.tactics.hitter,3)
            var kind:int={"dig":1,"dive":2,"spike":3,"set":4}.get(cpu.duty,1)
            return Vector2i(cpu.receiver,kind)
        if cpu.wall_at>g.clock:
            for uid in cpu.wall:
                if _home(g,uid):return Vector2i(uid,5)
        if cpu.receiver>=6 and cpu.duty=="set":
            # The other team's choice has not been disclosed yet.
            return Vector2i(g.zone_player(0,3).uid,5)
        return Vector2i(_passer(g),6)
    if g.phase=="dead":
        # The new rotation is applied at lineup. Keep the choice attached
        # to an actual athlete on the floor while the last point is shown.
        if g.serving_side==0:
            var next:int=g.roster.starters[posmod(g.rotations[0],6)]
            # A pending substitute may still be waiting on the bench.
            for runner in g.cpu.players(g,0):
                if runner.member_id==next:return Vector2i(runner.uid,7)
            return Vector2i(-1,7)
        return Vector2i(_passer(g),6)
    if g.serving_side!=0:return Vector2i(_passer(g),6)
    if g.phase=="ready" and g.active!=g.server:return Vector2i(g.server,7)
    return Vector2i(g.zone_player(0,3).uid,5)

func target(g)->int:
    var pick:=_pick(g)
    return pick.x if pick.x!=g.active and _home(g,pick.x) else -1

func intent(g)->String:
    return ["切换","接球","扑救","扣球","二传","拦网","防守","发球"][_pick(g).y]

func quick(g)->bool:
    if not enabled(g) or g.paused_play:return false
    var uid:=target(g)
    if uid<0:
        if _pick(g).x==g.active:g.tell("这球你来  ·  "+intent(g),.62)
        else:g.tell("发球员即将上场",.62)
        return false
    return take(g,uid)

func by_zone(g,zone:int)->bool:
    if not enabled(g) or not g.paused_play or g.pause_panel!="" or zone<1 or zone>6:return false
    var p=g.zone_player(0,zone)
    if not _home(g,p.uid) or p.zone!=zone:return false
    if p.uid!=g.active and not take(g,p.uid):return false
    g.resume()
    return true

func guiding(g)->bool:
    if follow_flight<0:return false
    # A first-pass approach may straddle the setter's contact. Do not
    # carry guidance to another teammate or into the following rally.
    return follow_flight==g.ball.flight_id or (g.tactics.pass_id==follow_flight and g.tactics.in_flight(g) and g.cpu.receiver==g.active)

func align_slot(g)->void:
    # When a middle is temporarily replaced his current number is 18.
    # Do not confuse that with an explicit request to follow the libero.
    if not g.libero_control:return
    var slot:int=g.reception.back_middle(g.rotations[0])
    if g.active==slot:return
    release_actor(g.human)
    g.active=slot
    g.human=g.athletes[slot]

func release_actor(p)->void:
    p.human=false
    p.sprinting=false
    p.guided_step=false
    p.manual_timing=false
    p.model.set_eyes(false)
    p.marker.visible=false

func take(g,uid:int)->bool:
    if not enabled(g) or not _home(g,uid) or uid==g.active:return false
    var next=g.athletes[uid]
    if g.tactics.incoming(g) and g.human.action!="set":
        # A guided human squares to the sideline. Restore the standard
        # facing offset for the AI before it raises its hands.
        g.cpu.stance=Vector3(g.cpu.predicted.x,.0,g.cpu.predicted.z+.267)
    release_actor(g.human)
    g.active=uid
    g.human=next
    g.jersey=next.number()
    g.libero_control=g.jersey==18
    g.plan.clear_aim()
    next.human=true
    next.guided_step=false
    next.manual_timing=g.assist.normal and next.free_to_act() and not next.blocking
    # A held serve, queued dive or swing must not transfer to another shirt.
    # Motions that have already started still finish on their original bodies.
    g.assist.clear()
    g.pad.serve_button=-1
    g.holding=false
    g.hold_auto_feed=false
    g.pass_call=false
    g.strike_timing=""
    g.platform_align=false
    g.manual_dir=Vector3.ZERO
    g.focus=false
    g.look_pitch=.0
    g.shot_pitch=-.129
    g.shot_yaw=atan2(next.position.x,15.) if g.serving() else .0
    if g.phase=="live" and g.cpu.receiver==uid and g.cpu.duty=="spike":
        g.shot_yaw=atan2(g.cpu.stance.x+.25,g.cpu.stance.z+7.05)
    g.mouse_idle=2.
    g.flash_clock=.0
    g.view.reset(g)
    g.spike_meter.reset()
    follow_flight=g.ball.flight_id if g.phase=="live" else -1
    g.tell("操控  %02d 号  %s"%[g.jersey,g.Roster.player_name(next.member_id)],.72)
    return true
