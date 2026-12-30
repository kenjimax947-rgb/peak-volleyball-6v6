extends Node3D
## Only Jolt and a measured touch can change the velocity of a live ball.
## The coach reads snapshots, never owns the ball or the human's transform.
const Athlete=preload("res://athlete.gd")
const Ball=preload("res://volleyball.gd")
const Air=preload("res://air.gd")
const Surface=preload("res://surfaces.gd")
const Touch=preload("res://touch.gd")
const Forecast=preload("res://shot_forecast.gd")
const Timing=preload("res://strike_timing.gd")
const Brain=preload("res://coach.gd")
const Roster=preload("res://roster.gd")
const SHIRTS=Roster.HOME
var roster=Roster.new()
var reception=preload("res://reception.gd").new()
# A queued substitution must not change the identity of the middle who is
# being relieved in the current rally, even when the libero hides his kit.
var field_starters:Array=[]
var stamina=preload("res://stamina.gd").new()
var libero_rest:=false
var libero_control:=false
const POSITIONS=[Vector3(3.,0,6.32),Vector3(2.72,0,1.76),Vector3(0,0,1.37),Vector3(-2.83,0,1.78),Vector3(-3.03,0,6.1),Vector3(0,0,6.65)]
const DRILLS=["match","spike","receive","set","block","dive","rush"]
const SKILLS={"set":"二传","dig":"垫球","dive":"鱼跃","block":"拦网","spike":"扣球","tip":"轻吊","serve":"发球","body":"碰身"}
var athletes:Array=[]
var ball
var cpu=Brain.new()
var tactics=preload("res://setter_book.gd").new()
var rng:=RandomNumberGenerator.new()
var draw_game:=true
var phase:="menu"
var mode:="match"
var difficulty:=1
var active:=3
var human
var jersey:=9
var autopilot:=false
var networked:=false
var clock:=0.
var phase_time:=0.
var score:=[0,0]
var rotations:=[0,0]
var goal:=5
var serving_side:=0
var server:=0
var charge:=.65
var holding:=false
var serve_tech:=""
var shot_yaw:=0.
var shot_pitch:=-.156
var strike_timing:=""
var aim_offset:=.0
var ball_velocity_before:=Vector3.ZERO
var focus:=false
var last_touch:=-1
var _controlled_at_contact:=-1
var last_kind:=""
var last_touch_time:=-10.
var last_team:=-1
var touches:=0
var last_crossed:=false
var last_legal_z:=0.
var touch_total:=0
var last_speed:=0.
var winner:=-1
var outcome:=""
var feedback:=""
var feedback_until:=0.
var pass_call:=false
var hit_stats:={}
var attempts:=0
var successes:=0
var success_this_point:=false
var lives:=3
var last_was_net:=false
var ball_before:=Vector3.ZERO
var wait_net:=0
var events:Array=[]
var stopped:=false
var strike_log:Array=[]
var fully_ready:=false
var replaying:=false
var game_serial:=0
var paused_play:=false
var manual_dir:=Vector3.ZERO
var hold_auto_feed:=false
var serving_offset:=0.
var approaches:=0
var approaches_before:=0
var last_miss:=""
var airborne_hits:=0
var missed_swings:=0
var training_reset:=0.
var feed_style:=0
var training_defense:=false
var set_defense:=false
var learning:=false
var running_lesson:=false
var platform_align:=false
var gentle_serve:=false
var hit_override:=""
var practiced:=false
var last_marker:=Vector3.INF
var last_floor:=Vector3.INF
var floor_incoming:=Vector3.ZERO

func setup_world(graphics:bool,seed_value:int=9417)->void:
    draw_game=graphics
    rng.seed=seed_value
    add_child(Surface.new())
    ball=Ball.new()
    ball.setup(graphics)
    add_child(ball)
    ball.body_entered.connect(_hardware)
    for i in 12:
        var p=Athlete.new()
        p.name="Athlete%d"%i
        add_child(p)
        p.stamina=stamina
        p.setup(i,graphics)
        athletes.append(p)
    fully_ready=true

func begin(selected:int=9,drill:String="match",level:int=1,bots:bool=false)->void:
    # Clear bonuses once per session. Rotations reuse the chosen athlete,
    # and the same node can represent #5 or #18 in different sessions.
    for p in athletes:p.set_training(0,0,0,0)
    jersey=selected if selected in SHIRTS else 9
    stamina.reset(drill=="match" and not learning)
    libero_rest=false
    libero_control=drill=="match" and jersey==18
    if drill=="match":roster.select(jersey)
    active=Roster.slot(jersey)
    human=athletes[active]
    autopilot=bots
    mode=drill
    difficulty=level
    game_serial+=1
    score=[0,0]
    rotations=[0,0]
    clock=0.
    hold_auto_feed=false
    attempts=0
    successes=0
    lives=3
    hit_stats={}
    missed_swings=0
    airborne_hits=0
    approaches=0
    strike_log.clear()
    serving_side=0 if mode not in ["receive","rush","dive","block"] else 1
    shot_yaw=0.
    shot_pitch=-.156
    events.clear()
    feedback=""
    feedback_until=0.
    cpu.reset()
    tactics.begin(mode=="set" and not autopilot and not learning)
    _opening_score()
    lineup()

func _opening_score()->void:
    pass

func participating(p)->bool:
    if mode=="match":return true
    if p.uid==active or p.uid==server:return true
    if mode=="spike":return not learning and training_defense and p.team==1
    if mode=="set":return p.team==0 or (set_defense and not learning and p.zone in [2,3,4])
    if mode=="block":return p.team==1 and p.uid in [7,9]
    return false

func on_court(id:int)->bool:
    for p in athletes:
        if p.visible and p.member_id==id:return true
    return false

func _assign_players()->void:
    # A node is a fixed slot on the team sheet. Only the uniform changes.
    # A player who picked a middle follows that slot; a player who picked
    # the libero follows the back middle, serving in their place when due.
    if mode=="match" and libero_control:
        active=reception.back_middle(rotations[0])
        human=athletes[active]
    field_starters=roster.starters.duplicate()
    for p in athletes:
        p.human=not autopilot and p.uid==active
        p.zone=reception.zone_of(p.uid,rotations[p.team])
        var id:int=field_starters[p.uid]
        if mode=="match":
            id=reception.next_member(self,p.uid)
        elif p.uid==active:id=Roster.home_id(jersey)
        elif p.uid%6 in [2,5] and p.zone in [5,6] and (p.team==1 or jersey!=18):id=12+p.team
        p.outfit(id)
    if mode=="match":jersey=human.number()

func lineup()->void:
    approaches_before=approaches
    last_miss=""
    var keep_position:bool=mode=="spike" and attempts>0 and not autopilot
    var current_position:Vector3=human.position
    phase="ready"
    phase_time=0.
    training_reset=0.
    stopped=false
    paused_play=false
    replaying=false
    winner=-1
    outcome=""
    last_touch=-1
    _controlled_at_contact=-1
    last_touch_time=-10.
    last_team=-1
    last_kind=""
    last_was_net=false
    last_floor=Vector3.INF
    floor_incoming=Vector3.ZERO
    last_crossed=false
    wait_net=0
    touch_total=0
    touches=0
    last_speed=0.
    holding=false
    charge=.58
    serve_tech=""
    success_this_point=false
    practiced=false
    pass_call=false
    focus=false
    strike_timing=""
    manual_dir=Vector3.ZERO
    aim_offset=0.
    hit_override=""
    cpu.clear_play()
    tactics.reset()
    cpu.routes.reset()
    if mode=="spike":cpu.routes.drill(self)
    _assign_players()
    if mode in ["spike","set","block","dive","rush","receive","learn_pass","learn_serve"]:
        var zone:int={"spike":4,"set":2,"block":3,"dive":6,"rush":6,"receive":6,"learn_pass":6,"learn_serve":1}[mode]
        var swap=zone_player(0,zone)
        swap.zone=human.zone
        human.zone=zone
    server=zone_player(serving_side,1).uid
    if mode=="spike":server=1 if active!=1 else 4
    elif mode=="set":server=5 if active!=5 else 0
    elif mode=="block":server=8
    elif mode=="learn_pass":server=7
    elif mode=="learn_serve":server=active
    for p in athletes:
        var start:Vector3=POSITIONS[p.zone-1]*p.side
        if mode=="match" and not learning:
            start=reception.spot(p.zone,rotations[p.team],p.team!=serving_side)*p.side
        if p.uid==server:
            if mode=="spike":start=Vector3(1.05,.0,1.85)
            elif mode=="set":start=Vector3(-1.7,.0,5.93)
            elif mode=="block":start=Vector3(-.36,.0,-1.16)
            elif mode=="learn_pass":start=Vector3(-.05,0,-3.15)
            else:start=Vector3(1.38*p.side,.0,9.39*p.side)
        if p.uid==active:
            if mode=="spike":
                start=current_position if keep_position else Vector3(-2.47,0,1.87)
            if mode in ["receive","dive","rush","learn_pass"]:start=Vector3(.0,0,5.42)
            if mode=="block":start=Vector3(0,0,.63)
            if mode=="set" and not learning:start=Vector3(.96,0,1.73)
        p.visible=participating(p)
        p.collision_layer=4 if p.visible else 0
        start.y=.003
        p.reset_at(start)
        p.serve_hold=p.uid==server and mode in ["match","receive","dive","rush","learn_serve"]
    _carry_ball()
    if server==active:shot_yaw=atan2(human.position.x,15.)
    elif mode=="spike":
        if not keep_position:shot_yaw=-.226
    else:shot_yaw=0.
    if mode=="set" and not learning:tactics.preview(self)
    emit_event("ready")

func zone_player(team:int,zone:int):
    for p in athletes:
        if p.team==team and p.zone==zone:return p
    return athletes[team*6]

func approach_pending()->bool:
    if learning and not running_lesson:return false
    if mode=="spike":return phase=="ready"
    return mode=="match" and phase=="live" and cpu.prepares_attack and cpu.receiver in range(6) and cpu.receiver!=active and cpu.routes.feet.has(active)

func approach_target()->Vector3:
    if learning and not running_lesson:return Vector3.INF
    if mode not in ["spike","match"] or not human:return Vector3.INF
    if approach_pending():
        if mode=="match" and tactics.waiting(self) and active!=tactics.hitter and cpu.support.has(active):
            return cpu.support[active]
        return cpu.routes.spot(human,mode=="spike")
    if phase=="live" and cpu.duty=="spike" and cpu.receiver==active and cpu.arrival>clock-.075:
        return cpu.stance
    return Vector3.INF

func approach_name()->String:
    if mode=="match" and tactics.waiting(self) and active!=tactics.hitter:
        return "掩护跑位" if active==tactics.decoy else "保护攻手"
    if mode=="match" and tactics.team==0 and tactics.runners.has(active):
        if cpu.duty=="spike" and active==tactics.hitter:return tactics.NAMES[tactics.route]
        if approach_pending():return tactics.NAMES[tactics.runners[active]]
    return cpu.routes.name_for(human,mode=="spike")

func _carry_ball()->void:
    var s=athletes[server]
    var point:Vector3=s.position+Vector3(-.27*s.side,1.31,-.505*s.side)
    if mode in ["spike","set","block","learn_pass"]:
        s.feed_pose="dig" if mode=="set" else "set"
        # Midpoint of the two posed hands plus the ball radius.
        point=s.position+s.basis*(Vector3(0,.995,-.59) if mode=="set" else Vector3(0,2.019,-.249))
    point.y=s.position.y+(point.y-s.position.y)*s.model.scale.y
    ball.hold(point)
    ball_before=point

func emit_event(tag:String,data:Dictionary={})->void:
    data.tag=tag
    data.time=clock
    events.append(data)
    if events.size()>96:events.pop_front()

func tell(line:String,seconds:float=.64)->void:
    feedback=line
    feedback_until=clock+seconds

func serving()->bool:
    return server==active and phase in ["ready","toss"] and mode in ["match","learn_serve"]

func toss(style:String="")->void:
    if phase!="ready":return
    if mode in ["spike","set","block","learn_pass"]:
        _feed()
        return
    var p=athletes[server]
    phase="toss"
    phase_time=0.
    serve_tech=style
    holding=p.human and style==""
    charge=.0 if holding else (.78 if style=="cut" else .5)
    if not p.human:charge=rng.randf_range(.5,.88)
    p.move_dir=Vector3.ZERO
    p.velocity=Vector3.ZERO
    p.serve_hold=false
    var future:Vector3=p.position+Vector3(.247*p.side,.486+2.15*p.model.scale.y,-.407*p.side)
    var spin:=Vector3(-2.8,1.,.0)
    ball.launch(Air.pass_speed(ball.position,future,.743,spin),spin)
    ball_before=ball.position
    emit_event("toss")

func _feed()->void:
    # An ordinary physical throw starts a drill. No scripted follow-through.
    var p=athletes[server]
    var aim:Vector3
    var t:float
    var who:=active
    var kind:="spike"
    var omega:=Vector3(-4,.6,1.)
    if mode=="spike":
        aim=cpu.set_target(self,human,true)
        var fast:bool=cpu.routes.drill_time<.95
        t=cpu.routes.drill_time+rng.randf_range(-.038,.068 if fast else .13)
        t+=human.hang_extra
        cpu.set_release=aim
        p.start_move("set",ball.position)
        last_team=0
        touches=2
    elif mode=="learn_pass":
        aim=human.position+Vector3(.0,1.015*human.model.scale.y,-.59)
        t=1.65
        kind="dig"
        p.start_move("set",ball.position)
        last_team=1
        touches=0
    elif mode=="set":
        aim=human.position+Vector3(rng.randf_range(-.95,.95),2.032*human.model.scale.y,-.27+rng.randf_range(-.34,.34))
        if learning:aim=human.position+Vector3(.0,2.04*human.model.scale.y,-.26)
        t=1.35
        kind="set"
        p.start_move("dig",ball.position)
        last_team=0
        touches=1
    else:
        # Toss a live ball to a rival. They too have to run, jump and connect.
        who=9 if attempts%2==0 else 7
        var attacker=athletes[who]
        var lift:int=human.jump_level if not learning and attempts%2==1 else 0
        attacker.set_training(0,0,lift,0)
        aim=Vector3(rng.randf_range(-.85,.85),2.89+Athlete.Growth.jump_bonus(lift),-.59)
        cpu.set_release=aim
        t=1.14+attacker.hang_extra
        last_team=1
        touches=2
        p.start_move("set",ball.position)
    # In a drill the ready pose already holds the ball at hand contact.
    # Continue the follow-through instead of restarting the wind-up.
    p.feed_pose=""
    p.swing=.0
    p.contact_used=true
    phase="live"
    phase_time=0.
    var velocity:=Air.pass_speed(ball.position,aim,t,omega)
    last_touch=server
    last_kind="set" if kind=="spike" else "dig"
    last_touch_time=clock
    ball.launch(velocity,omega)
    ball_before=ball.position
    last_legal_z=ball.position.z
    cpu.observe(self,velocity,omega,kind,who)
    if mode=="set":tactics.read_pass(self)
    emit_event("feed",{"aim":aim})

func jump(block:bool=false)->bool:
    if phase not in ["ready","toss","live"] or serving():return false
    if mode=="match" and block and human.shirt_id in [12,13]:
        tell("自由人不能拦网")
        return false
    var height:float=cpu.block_height(human) if block and phase=="live" else INF
    if human.jump(block,false,cpu.approach_lift(human,clock) if phase=="live" else .0,height):
        approaches+=1
        emit_event("jump",{"block":block})
        return true
    return false

func command(key:String)->bool:
    if mode=="set" and tactics.completed:return false
    if paused_play or replaying or phase not in ["ready","toss","live"]:return false
    if serving():
        if phase=="ready" and key in ["main","power","cut","jump","alt"]:
            toss("cut" if key=="cut" else ("float" if key=="alt" else ""))
            return true
        return false
    if key=="jump":return jump(false)
    if key=="block":return jump(true)
    if key=="call" and mode=="match":
        if jersey==18:
            tell("自由人负责后排防守")
            return false
        if not pass_call:
            pass_call=true
            tactics.request_ball(self)
        tell("连续被拦，转移进攻" if tactics.waiting(self) and tactics.reason=="连续被拦换点" else "已向二传要球")
        return true
    if phase=="ready" and mode in ["spike","set","block","learn_pass"] and key in ["main","call"]:
        _feed()
        return true
    if phase!="live" or human.blocking:return false
    var high:bool=human.airborne or human.prep>=0.
    var what:="dig"
    if key=="dive":what="dive"
    elif key=="alt":what="tip" if high else "set"
    elif key in ["cut","power"]:what="spike"
    elif key=="set":what="set"
    elif high:what="spike"
    var t:float=Athlete.SWING_START[what]
    var point:=Air.position_after(ball.position,ball.linear_velocity,ball.angular_velocity,t,ball.age)
    if high:point-=human.velocity*t+Air.FLOOR*t*t*.5
    if human.start_move(what,point,key):
        strike_timing=timing_for_swing() if high and what=="spike" else ""
        emit_event("swing",{"move":what})
        return true
    return false

func release()->void:
    holding=false

func _serve_speed(p,source:Vector3=Vector3.INF)->Array:
    var side:float=1. if networked and source.is_finite() else p.side
    var omega:=Vector3(-13.*side,.87,0.)
    var spin_side:=side if networked else 1.
    if serve_tech=="cut":omega=Vector3(-9.*spin_side,32.,.0)
    if serve_tech=="float":omega=Vector3(-.95*spin_side,.8,.61*spin_side)
    if not p.human:
        var goal_pos:Vector3=cpu.service_target(self,p)
        var duration:=maxf(1.14,Air.horizontal(goal_pos-ball.position).length()/15.5)+rng.randf_range(.036,.132)
        if p.team==1 and cpu.tour_rank>=0.:duration+=.165-.101*cpu.tour_rank
        if mode in ["dive","rush","receive"]:
            duration=1.39 if mode=="receive" else maxf(.99,1.29-.024*successes)
        var serve:=Air.pass_speed(ball.position,goal_pos,duration,omega)
        return Air.faster_serve(ball.position,serve,omega,p.serve_scale)
    var d:=Vector3(-sin(shot_yaw),0,-cos(shot_yaw))
    var v:Vector3=d*(13.38+3.42*charge)+Vector3.UP*(4.91-1.25*charge+(shot_pitch+.156)*6.4)
    return Air.faster_serve(source if source.is_finite() else ball.position,v,omega,p.serve_scale)

func timing_for_swing()->String:
    if not human.manual_timing or cpu.receiver!=active or cpu.duty!="spike":return ""
    return Timing.window(cpu.arrival-clock)

func pending_shot_style()->String:
    return ""

func wrist_pitch(_kind:String)->float:
    return shot_pitch

func projected_shot()->Dictionary:
    var source:Vector3
    var combo:Array
    if serving():
        source=Vector3(human.position.x,.483+2.15*human.model.scale.y,human.position.z)+Vector3(.249,0,-.413)
        combo=_serve_speed(human,source)
    else:
        # Preview the descending ball near the hand, not an earlier location
        # high above the hitter. A preview has no access to apply impulses.
        var eta:float=human.jump_v/Air.GRAVITY-human.jump_clock
        if cpu.receiver==active and cpu.duty=="spike":
            eta=cpu.arrival-clock
            if human.manual_timing and eta<=Timing.OPEN:
                eta=Athlete.SWING_START.spike
        if human.action in ["spike","tip"]:eta=-human.swing
        eta=clampf(eta,.0,.54+human.hang_extra)
        source=Air.position_after(ball.position,ball.linear_velocity,ball.angular_velocity,eta,ball.age)
        var from_net:float=human.position.y+human.velocity.y*eta-.5*Air.GRAVITY*eta*eta
        if not human.manual_timing:source.y=minf(source.y,from_net+2.21*human.model.scale.y)
        var vin:Vector3=ball.linear_velocity+(Air.FLOOR+Air.aerodynamic(ball.linear_velocity,ball.angular_velocity,ball.age))*eta
        var forward:=Vector3(-sin(shot_yaw),0,-cos(shot_yaw))
        var kind:String="tip" if human.action=="tip" else human.move_style if human.action=="spike" else pending_shot_style()
        var pitch:=wrist_pitch(kind)
        var timing:String=strike_timing if human.action=="spike" else "" if kind=="tip" else timing_for_swing()
        if human.airborne and not human.contact_used:
            var predicted:=Forecast.landing(human,source,vin,eta,shot_yaw,pitch,kind,timing)
            if not predicted.is_empty():return predicted
        var delta:Vector3=human.to_local(source-human.velocity*eta-Air.FLOOR*eta*eta*.5)/human.model.scale-Athlete.Stroke.POCKET
        var stretch:float=human.attack.strain if human.action in ["tip","spike"] else Athlete.Stroke.effort(delta)
        var contact:={"normal":forward*.98+Vector3.UP*.095,"hv":forward*9.6-Vector3.UP*1.7,"stretch":stretch}
        combo=Touch.shot(forward,pitch,kind,vin,human.velocity,contact,.945-.34*stretch,.0,absf(source.z),human.power_factor(),source.y)
        combo=Timing.shape(combo,timing)
    return Air.outgoing(source,combo[0],combo[1])

func _contact()->void:
    if not ball.in_play:return
    var best:={}
    var first:=INF
    for p in athletes:
        if p.uid==last_touch and clock-last_touch_time<.288:continue
        if phase=="toss" and p.uid!=server:continue
        if training_reset>0. or not p.visible:continue
        if mode=="set" and tactics.completed and p.team==0:continue
        if mode=="spike" and p.uid==server:continue
        if absf(p.position.x-ball.position.x)>1.43 or absf(p.position.z-ball.position.z)>1.89:continue
        var kind:String=p.contact_kind()
        if phase=="toss" and kind!="serve":continue
        # Wind-up and recovery never disable a player's head or torso.
        # Resolve whichever moving surface the ball actually reached first.
        var parts:=[]
        if kind!="":parts.append(kind)
        if phase=="live" and ball.position.y<=2.04*p.model.scale.y+p.position.y:parts.append("body")
        for surface in parts:
            if surface!="block" and p.side*ball.position.z<-.065:continue
            if surface=="block" and last_kind=="set" and p.side*ball.position.z<0.:continue
            var hit=Touch.probe(p,ball_before,ball.position,maxf(.001,get_physics_process_delta_time()),surface)
            if not hit or hit.time>=first:continue
            if surface in ["body","block"]:
                var normal:Vector3=hit.normal
                if surface=="block":
                    # A balanced palm redirects a drive down. The forearm
                    # and edges of the hand still give glancing ricochets.
                    var square:=smoothstep(.18,.81,-normal.z*p.side)
                    var palm:=1. if hit.part%6<=2 else .46
                    var press:=square*palm*smoothstep(.33,.65,p.position.y)
                    var high:=smoothstep(2.59,2.86,ball.position.y)
                    var over:=1.-smoothstep(.012,.198,ball.position.z*p.side)
                    var tilt:=.075-(.136+.135*press)*high*over
                    normal=normal.lerp(Vector3(0,tilt,-p.side),.562+.231*press).normalized()
                if (ball.linear_velocity-hit.hv.limit_length(6.)).dot(normal)<=.0:
                    hit.contact_normal=normal
                else:continue
            first=hit.time
            best=hit
    if best:_resolve(best)

# Follow-through, replay and the point belong to whoever actually played
# the ball even if input moved to a teammate during the flight.
func player_contact()->bool:
    return last_touch>=0 and last_touch==(_controlled_at_contact if _controlled_at_contact>=0 else active)

func _resolve(hit:Dictionary)->void:
    var p=athletes[hit.id]
    var kind:String=hit.kind
    var was_serve:bool=phase=="toss"
    var team:int=p.team
    var omega:Vector3
    var out:Vector3
    var who:=-1
    var intention:="dig"
    var q:float=Touch.quality(p,hit)
    var incoming:Vector3=ball.linear_velocity
    var normal:Vector3=hit.get("contact_normal",hit.normal)
    var block_speed:Vector3=Vector3(hit.hv).limit_length(6.)
    # A departing ball brushing the back of a passive collider is not a touch.
    if kind in ["block","body"] and (incoming-block_speed).dot(normal)>=0.:return
    if kind=="block":
        if last_team==team:return
        if last_kind=="serve" and mode=="match":
            point(1-team,"拦发球违例")
            return
        if mode=="match" and (p.zone not in [2,3,4] or p.shirt_id in [12,13]):
            point(1-team,"后排拦网")
            return
    if last_team!=team or last_crossed:touches=0
    if not was_serve and p.uid==last_touch and last_kind!="block":
        point(1-team,"连击")
        return
    if kind=="block":touches=0
    else:touches+=1
    if touches>3:
        point(1-team,"四次击球")
        return
    var strike:bool=kind in ["spike","tip"]
    if strike and mode=="match" and ball.position.y-Air.R>2.43 and (p.shirt_id in [12,13] or (p.zone in [1,5,6] and p.airborne and p.takeoff.z*p.side<3.)):
        point(1-team,"后排进攻违例")
        return
    var result:Array
    var planned:=false
    if kind=="serve":
        phase="live"
        phase_time=.0
        touches=0
        result=_serve_speed(p)
    elif kind=="block" or kind=="body":
        var bounce:Array=ball.deflect(normal,block_speed,.49*p.block_scale if kind=="block" else .32)
        if bounce.is_empty():return
        out=bounce[0]
        omega=bounce[1]
        if kind=="body":q=.32
    elif strike:
        if p.human:
            var forward:=Vector3(-sin(shot_yaw),0,-cos(shot_yaw))
            var style:String="tip" if kind=="tip" else p.move_style
            result=Touch.shot(forward,wrist_pitch(style),style,incoming,p.velocity,hit,q,.0,absf(ball.position.z),p.power_factor(),ball.position.y)
            result=Timing.shape(result,strike_timing)
        else:result=cpu.attack(self,p,q,kind=="tip",hit)
    elif touches>=3:
        result=cpu.free_ball(self,p,q)
    elif touches==1:
        who=cpu.setter(self,team,p.uid)
        result=cpu.pass_ball(self,p,athletes[who],q)
        intention="set"
    else:
        planned=tactics.called(self,p,kind)
        if planned:
            result=tactics.release(self,q)
            who=tactics.hitter
        else:
            who=cpu.hitter(self,team,p.uid)
            result=cpu.set_ball(self,p,athletes[who],q)
        intention="spike"
    if result:
        out=result[0].limit_length(Air.MAX_SPEED)
        # A float serve drives through the centre with a firm palm. An
        # off-axis torque here would cancel the low-spin flutter entirely.
        var lever:Vector3=Vector3.ZERO if kind=="serve" and serve_tech=="float" else -hit.normal*Air.R
        omega=ball.strike(out,result[1],lever)
    p.contact_used=true
    p.flash=.18
    if p.action in ["spike","tip"] and p.stroke_result=="":
        p.stroke_result=("擦腕过渡" if hit.part==11 else p.attack.description) if strike else "身体触球"
        if strike and p.human and strike_timing!="":p.stroke_result=strike_timing
    if strike and team==0 and touches==3:tactics.finish(self,p)
    last_touch=p.uid
    _controlled_at_contact=active
    last_touch_time=clock
    last_team=team
    last_kind=kind
    last_legal_z=ball.position.z
    last_crossed=false
    last_was_net=false
    touch_total+=1
    last_speed=out.length()*3.6
    hit_stats[kind]=hit_stats.get(kind,0)+1
    if p.uid==active and strike:
        practiced=true
        if p.airborne:airborne_hits+=1
    if mode=="spike" and training_defense and not learning and team==1 and kind in ["dig","dive","set"]:
        point(1,"对方救起")
    if p.uid==active and ((learning and mode=="set" and kind=="set") or (mode in ["receive","learn_pass"] and kind in ["dig","dive"]) or (mode in ["rush","dive"] and kind=="dive") or (mode=="block" and kind=="block")):
        success_this_point=true
        training_reset=clock+(1.44 if kind=="block" else .76)
    var detail={"id":p.uid,"move":kind,"at":ball.position,"incoming":incoming,"v":out,"spin":omega,"q":q,"part":hit.part,"gap":hit.gap}
    if strike:
        detail.lift=maxf(.0,p.position.y-p.takeoff.y) if p.airborne else .0
        if p.human:detail.timing=strike_timing
        detail.take=p.attack.take
        detail.offset=p.attack.offset
        detail.strain=hit.get("stretch",.0)
        detail.hand=hit.hv
        detail.normal=hit.normal
    strike_log.append(detail)
    if strike_log.size()>160:strike_log.pop_front()
    emit_event("touch",detail.duplicate())
    if p.uid==active:
        var skill:String=SKILLS[kind]
        if strike:skill=p.stroke_result
        tell(("%s  ·  %d km/h"%[skill,roundi(last_speed)]) if kind not in ["dig","set"] else ("稳稳接起" if q>.74 else "勉强救起") if kind=="dig" else "二传出手",.62)
    if kind in ["block","body"]:cpu.rebound(self,out,omega)
    else:cpu.observe(self,out,omega,intention,who)
    if kind=="serve" and mode=="match" and not learning:reception.release(self)
    if intention=="set":tactics.read_pass(self,q)
    if intention=="spike" and kind=="set" and (planned or p.uid==active):
        tactics.launched(self,who,out,omega)
        if not learning and tactics.used!=0:p.set_follow=(p.basis.inverse()*out).normalized()
    if kind=="set" or touches>=2:pass_call=false

func _hardware(body:Node)->void:
    if not ball.in_play or paused_play or replaying:return
    var surface:=str(body.name)
    if surface=="Floor":
        ball.bounces+=1
        if phase=="dead":
            if ball.bounces<4:emit_event("bounce")
            return
        if phase not in ["live","toss"]:return
        var spot:Vector3=ball.position
        # Use the crossing of the contact plane, not the point to which a
        # first Jolt bounce has already advanced by the end of this tick.
        if ball_velocity_before.y<-.01 and ball_before.y<.62:
            var delta:float=maxf(.0001,get_physics_process_delta_time())
            var frac:=clampf((Air.R-ball_before.y)/ball_velocity_before.y,-delta,delta)
            spot=ball_before+Air.horizontal(ball_velocity_before)*frac
        spot.y=0
        last_floor=spot
        floor_incoming=ball_velocity_before
        var other:int=1-(last_team if last_team>=0 else serving_side)
        if phase=="toss":point(1-serving_side,"发球落地")
        elif not Air.in_bounds(spot):point(other,"出界")
        else:
            var win:int=1 if spot.z>0. else 0
            var cause:String="触网落地" if last_was_net else (str(SKILLS.get(last_kind,"落地"))+"得分" if win==last_team else "球落本方")
            point(win,cause)
    elif surface.begins_with("Antenna") or surface.begins_with("Post") or surface=="Ceiling":
        point(1-maxi(0,last_team),"触标志杆" if surface.begins_with("Antenna") else "场外碰撞")
    elif surface in ["Tape","Mesh","Cord"] and phase=="live":
        if not last_was_net:emit_event("net")
        last_was_net=true
        wait_net=2

func point_label()->String:
    # Keep the referee's reason and the wire format unchanged. Only call
    # a touch-out when the opponent actually blocked the scoring attack.
    if networked or last_kind!="block" or last_team==winner or outcome not in ["出界","球落本方"]:return outcome
    if touch_total<2 or strike_log.size()<2:return outcome
    var attack:Dictionary=strike_log[-2]
    if attack.move not in ["spike","tip"] or athletes[attack.id].team!=winner:return outcome
    return "打手出界" if outcome=="出界" else "打手得分"

func point(team:int,reason:String)->void:
    if phase not in ["live","toss"]:return
    phase="dead"
    phase_time=0.
    winner=team
    outcome=reason
    tactics.record_point(self)
    focus=false
    if mode=="match":
        score[team]+=1
        if serving_side!=team:
            rotations[team]=(rotations[team]+1)%6
            serving_side=team
    else:
        attempts+=1
        if mode=="spike":
            success_this_point=practiced and team==0 and ((last_touch==active and last_kind in ["spike","tip"]) or last_kind in ["body","block"] and last_team==1)
        # Grade a playable delivery by the attacker's real jump and touch.
        # Let the rally reach the floor even when the swing went long.
        if mode=="set" and not learning:success_this_point=tactics.completed
        if success_this_point:successes+=1
        elif mode=="rush":lives-=1
    emit_event("point",{"winner":winner,"reason":reason})

func requested_runner(side:int)->int:
    return active if side==0 and pass_call and not autopilot else -1

func _drive_humans()->void:
    if not autopilot:
        human.move_dir=manual_dir if phase in ["ready","live","toss"] and not serving() else Vector3.ZERO
        if serving() and phase=="ready":
            human.move_dir=Vector3(manual_dir.x,0,0)
            human.speed_limit=4.87*human.speed_factor()
        else:human.speed_limit=human.run_pace()
        if phase!="toss" and not serving() and human.action!="dive" and not platform_align:
            human.facing=shot_yaw
        if serving():human.position.x=clampf(human.position.x,-4.25,4.25)

func _physics_process(dt:float)->void:
    if not fully_ready or paused_play or replaying or phase in ["menu","end"]:return
    stamina.tick(athletes,phase,dt,phase_time)
    clock+=dt
    phase_time+=dt
    if phase=="dead":
        if phase_time>1.82:
            if (mode=="match" and maxi(score[0],score[1])>=goal and absi(score[0]-score[1])>=2) or (mode=="rush" and lives<=0) or (mode not in ["match","rush"] and attempts>=8):
                phase="end"
                emit_event("end")
            else:lineup()
            return
    if phase=="live" and wait_net>0:
        wait_net-=1
        if wait_net==0:cpu.rebound(self,ball.linear_velocity,ball.angular_velocity)
    if phase=="toss":
        var thrower=athletes[server]
        if holding:charge=clampf((phase_time-.035)/.51,.0,1.)
        if phase_time>=.743-.33-Athlete.JUMP_PREP and not thrower.airborne and thrower.prep<0. and phase_time<.45:
            thrower.jump(false,true)
        if phase_time>=.743-Athlete.SWING_START.serve and thrower.action=="" and phase_time<.68:
            var target:Vector3=thrower.position+Vector3(.25*thrower.side,2.15*thrower.model.scale.y,-.40*thrower.side)
            thrower.start_move("serve",target)
    tactics.tick(self)
    cpu.tick(self,dt)
    _drive_humans()
    for p in athletes:
        if not p.visible:continue
        p.attack.approach_eta=INF
        if phase=="live" and p.uid==cpu.receiver and cpu.duty=="spike" and not p.blocking:
            if Air.horizontal(cpu.stance-p.position).length()<2.18:
                p.attack.approach_eta=cpu.arrival-clock-p.hang_extra
            if p.prep>=0. and p.prep<dt:
                var drift:Vector3=Air.horizontal(p.velocity)*p.launch_fraction()*maxf(.0,cpu.arrival-clock)
                p.attack.read_set(p.to_local(cpu.predicted-drift))
        p.update_motor(dt)
        # A player handed to the CPU can still be decelerating after a
        # switch or disconnect. Apply the same boundary to the whole row.
        if mode=="match" and not learning and phase in ["ready","toss"] and p.team!=serving_side:
            reception.limit_step(self,p)
        if p.human and p.swing>.129 and p.swing<.129+dt and not p.contact_used and p.action in ["spike","tip"]:
            missed_swings+=1
            var shortfall:float=Air.horizontal(p.takeoff-cpu.stance).length()
            var early:float=cpu.arrival-clock+p.swing
            last_miss="手掌没碰到球，朝来球方向调整"
            if cpu.receiver==p.uid and cpu.duty=="spike":
                if shortfall>.70:last_miss="偏离起跳点，先跟蓝圈再起跳"
                elif early>.082:last_miss="挥臂太早，等球再落一点"
                elif early<-.070:last_miss="挥臂太晚，提前一点出手"
            tell("挥空  ·  "+last_miss,.77)
    if phase=="ready":
        _carry_ball()
        if mode=="set" and not learning and tactics.selected!=0 and Air.horizontal(human.position+Vector3(0,0,-.267)-tactics.origin).length()>.115:
            tactics.preview(self)
        var automatic:bool=autopilot or (mode!="set" and (mode!="spike" or feed_style!=0))
        if not learning and automatic and not hold_auto_feed and phase_time>(1.95 if mode=="spike" else 1.22) and not athletes[server].human:toss()
    elif phase in ["live","toss"]:
        if phase=="live":
            var current:Vector3=ball.position
            if last_legal_z*current.z<0.:
                last_crossed=true
                var across:=ball_before.lerp(current,clampf(absf(ball_before.z)/maxf(.00001,absf(current.z-ball_before.z)),0.,1.))
                if absf(across.x)>4.5 or across.y<1.46:
                    point(1-maxi(last_team,0),"网外过球")
                last_legal_z=current.z
            if training_reset>0. and clock>=training_reset:point(0,"练习成功")
        if phase in ["live","toss"] and ball.position.y>.12:_contact()
        if phase in ["live","toss"] and (absf(ball.position.x)>18. or absf(ball.position.z)>21. or ball.position.y<-.25 or clock-last_touch_time>6. and phase_time>6.):
            point(1-(last_team if last_team>=0 else serving_side),"出界")
        ball_before=ball.position
        ball_velocity_before=ball.linear_velocity
    var near_ball:bool=Air.horizontal(ball.position-human.position).length()<2.28 and ball.position.y>1.74
    focus=not autopilot and phase=="live" and human.airborne and not human.blocking and near_ball and ball.position.y-human.position.y<3.95 and human.velocity.y> -2.9 and clock-last_touch_time>.085 and not human.contact_used
