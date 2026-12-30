extends RefCounted
## Presentation only. Both home and away play facing the net from +Z.
## Court / roster IDs stay canonical, so scores and control never swap teams.
const Frame=preload("res://net/frame.gd")
const Stroke=preload("res://spike_motion.gd")
var tick:=-1
var rally:=0
var side:=1.
var target:=PackedFloat32Array()
var pending_style:=""
var _blend:=.0
var _last_clock:=.0
var _previous_ball:=Vector3.ZERO
var _previous_rot:=Quaternion.IDENTITY
var _previous:=PackedVector3Array()
var _yaw:=PackedFloat32Array()
var _ready:=false
var _velocity:=Vector3.ZERO
var _air:=false

func begin(g,n)->void:
    _ready=false
    tick=-1
    rally=0
    _previous.resize(12)
    _yaw.resize(12)
    target.clear()
    pending_style=""
    g.active=n.members[n.me].slot
    side=1. if g.active<6 else -1.
    g.networked=true
    g.human=g.athletes[g.active]
    g.phase="ready"
    g.mode="match"
    g.goal=n.goal
    g.paused_play=false
    g.pause_panel=""
    g.third_person=g.preferences.wide(0)
    g.stage_time=.0
    g.replay_frames.clear()
    g.events.clear()
    g.focus=false
    g.manual_dir=Vector3.ZERO
    g.mouse_idle=2.
    g.shot_yaw=.0
    g.shot_pitch=-.129
    g.look_pitch=.0
    g.phase_time=.0
    g.clock=.0
    g.last_floor=Vector3.INF
    g.last_touch=-1
    g.last_kind=""
    g.last_team=-1
    g.last_step=-1.
    g.last_brake=-1.
    g.outcome=""
    g._controlled_at_contact=-1
    g.score=[0,0]
    g.tactics.begin(false)
    g.cpu.reset()
    g.stamina.reset(true)
    g.assist.choose(0)
    g.ball.hold(Vector3(1.62*side,1.2,9.12*side))
    g.ball.visible=true
    g._reset_stands()
    g._set_campus(118)
    g.hall.set_score(0,0)
    g.spike_meter.reset()
    g.impact.reset()
    g.whistle_at=-1.
    for p in g.athletes:
        p.outfit(p.uid)
        g.gallery.set_material(p,0)
        var level:int=n.levels[p.team]
        p.set_training(level,level,level,level,level,level,level,level)
        p.model.position.y=.0
        p.model.set_eyes(false)
        p.visible=true
        p.marker.visible=false
        p.reset_at(g.POSITIONS[p.uid%6]*side*p.side)
        p.zone=p.uid%6+1
        p.human=n.owners.has(p.uid)
    g.view.reset(g)
    g._capture_mouse(true)

func _vec(i:int)->Vector3:
    return Vector3(target[i]*side,target[i+1],target[i+2]*side)

func _ball_rot()->Quaternion:
    var d:=target
    var q:=Quaternion(d[53],d[54],d[55],d[56]).normalized()
    return Quaternion(Vector3.UP,PI)*q if side<0. else q

func receive(g,n,buf:PackedByteArray)->bool:
    var d:=Frame.unpack(buf,n.round_id,tick)
    if d.is_empty():return false
    var owned:={}
    var local:=-1
    for i in 12:
        var peer:=int(d[Frame.HEADER+Frame.STRIDE*i+40])
        if peer==0:continue
        if n.members.has(peer) and (int(n.members[peer].slot)<6)!=(i<6):return false
        owned[i]=peer
        if peer==n.me:local=i
    if local<0 or (local<6)!=(side>0.):return false
    var next_rally:=buf.decode_u16(12)
    var reset:bool=not _ready or next_rally!=rally
    var changed:bool=reset or g.active!=local
    var jump_ticks:int=buf.decode_u32(4)-tick
    tick=buf.decode_u32(4)
    rally=next_rally
    target=d
    n.owners=owned
    if changed:
        g.human.model.set_eyes(false)
        g.human.marker.visible=false
        g.active=local
        g.human=g.athletes[local]
        g.look_pitch=0.
        g.mouse_idle=1.
    if reset:
        g.outcome=""
        g.impact.reset()
        g.last_floor_cue=""
        g.spike_meter.reset()
        g.whistle_at=-1.
        g.calls.silence()
        g.floor_incoming=Vector3.ZERO
        g.feedback=""
        n.message=""
    var a:=Frame.HEADER+local*Frame.STRIDE
    if changed or (int(d[a+41])==(n.aim_revision&65535) and g.mouse_idle>.12):
        g.shot_yaw=d[a+32]
        g.shot_pitch=d[a+33]
    n.help_mode=int(d[a+34])
    g.assist.style=n.help_mode
    g.human.manual_timing=g.assist.normal
    pending_style=Frame.STYLES[int(d[a+35])]
    n.route=int(d[a+36])
    n.suggested=int(d[a+37])
    n.marker=Vector3.INF if d[a+38]<-50. else Vector3(d[a+38]*side,.0,d[a+39]*side)
    n.asked=int(d[68+g.human.team])==g.active
    n.countdown=d[6]
    n.pace=d[14]
    _last_clock=buf.decode_float(8)
    g.clock=_last_clock
    g.phase=Frame.PHASES[int(d[0])]
    g.phase_time=d[1]
    if n.score[0]!=int(d[2]) or n.score[1]!=int(d[3]):
        n.score=[int(d[2]),int(d[3])]
        g.hall.set_score(n.score[0],n.score[1])
    g.score=n.score.duplicate()
    g.serving_side=int(d[4])
    g.server=int(d[5])
    g.charge=d[7]
    g.serve_tech=Frame.STYLES[int(d[8])]
    g.last_touch=int(d[9])
    g.last_team=-1 if g.last_touch<0 else int(g.last_touch>=6)
    g.last_kind=Frame.MOVES[int(d[10])]
    g.last_touch_time=g.clock-d[11]
    g.touches=int(d[12])
    g.winner=int(d[13])
    g.touch_total=int(d[15])
    g.last_speed=d[58]
    g.last_floor=Vector3.INF if d[42]<-10. else _vec(41)
    g.last_was_net=bool(int(d[63])&4)
    g.holding=bool(d[71])
    var cpu=g.cpu
    cpu.receiver=int(d[16])
    cpu.duty=Frame.MOVES[int(d[17])]
    cpu.arrival=g.clock+d[18]
    cpu.wall_at=g.clock+d[19]
    cpu.wall.clear()
    cpu.assignments.clear()
    for j in 3:
        var uid:=int(d[20+j])
        if uid>=0:
            cpu.wall.append(uid)
            cpu.assignments[uid]=_vec(23+j*3)
    cpu.stance=_vec(32)
    cpu.predicted=_vec(35)
    cpu.floor_hit=_vec(38)
    cpu.prepares_attack=bool(int(d[63])&8)
    g.ball.flight_id=buf.decode_u16(14)
    g.ball.age=d[57]
    g.ball.linear_velocity=_vec(47)
    g.ball.angular_velocity=_vec(50)
    var t=g.tactics
    t.route=int(d[59])
    t.selected=n.route
    t.setter=int(d[60])
    t.hitter=int(d[61])
    t.decoy=int(d[62])
    t.team=int(d[70])
    t.target=Vector3.INF if d[65]<-10. else _vec(64)
    t.duration=d[67]
    t.pass_id=g.ball.flight_id if int(d[63])&1 else -1
    t.delivery=g.ball.flight_id if int(d[63])&2 else -1
    g.focus=bool(g.phase=="live" and cpu.duty=="spike" and cpu.receiver==local and n.pace<.99)
    _previous_ball=g.ball.position
    _previous_rot=g.ball.quaternion
    for p in g.athletes:
        _previous[p.uid]=p.position
        _yaw[p.uid]=p.rotation.y
        _actor(g,p,owned.has(p.uid),reset)
    _blend=1. if reset or jump_ticks>16 else .0
    _ready=true
    if _blend>=1.:animate(g,n,.0)
    if changed:g.view.reset(g)
    return true

func _actor(g,p,is_human:bool,reset:bool)->void:
    var a:int=Frame.HEADER+p.uid*Frame.STRIDE
    var d:=target
    if reset or p.member_id!=int(d[a+7]):
        p.outfit(int(d[a+7]))
        p.reset_at(_vec(a))
    p.human=is_human
    p.velocity=_vec(a+3)
    p.zone=int(d[a+8])
    var flags:=int(d[a+9])
    p.airborne=bool(flags&1)
    p.blocking=bool(flags&2)
    p.serve_hold=bool(flags&4)
    p.serve_jump=bool(flags&8)
    p.contact_used=bool(flags&16)
    p.swung_this_jump=bool(flags&32)
    p.mirror_dive=bool(flags&64)
    p.sprinting=bool(flags&128)
    p.action=Frame.MOVES[int(d[a+10])]
    p.move_style=Frame.STYLES[int(d[a+11])]
    p.swing=d[a+12]
    p.windup=maxf(.001,d[a+13])
    p.prep=d[a+14]
    p.jump_clock=d[a+15]
    p.jump_v=d[a+16]
    p.landing=d[a+17]
    p.reach=Vector3(d[a+18],d[a+19],d[a+20])
    p.set_follow=Vector3(d[a+21],d[a+22],d[a+23])
    p.attack._rhythm=d[a+24]
    p.attack._load_side=d[a+25]
    p.attack._load_depth=d[a+26]
    p.attack.backswing="round" if d[a+27] else "spike"
    p.head_pitch=d[a+28]
    p.plant_time=d[a+29]
    p.plant_weight=d[a+30]
    g.stamina._energy[p.member_id]=d[a+31]
    if p.action in ["spike","tip"]:
        p.attack.plan(p.model,(p.reach+Stroke.POCKET)*p.model.scale,p.action,p.move_style,p.reach_factor())

func animate(g,n,dt:float)->void:
    if not _ready:return
    _blend=minf(1.,_blend+dt*40.)
    var b=g.ball
    b.position=_previous_ball.lerp(_vec(44),_blend)
    b.quaternion=_previous_rot.slerp(_ball_rot(),_blend).normalized()
    var cycle:=floori(g.human.gait/PI)
    var sim_dt:float=dt*n.pace if n.countdown<=.0 else .0
    for p in g.athletes:
        var a:int=Frame.HEADER+Frame.STRIDE*p.uid
        p.position=_previous[p.uid].lerp(_vec(a),_blend)
        p.rotation.y=lerp_angle(_yaw[p.uid],target[a+6]+(PI if side<0 else 0.),_blend)
        p.facing=p.rotation.y
        p.body_clock+=sim_dt
        p.feet.advance(p,sim_dt)
        p._pose(sim_dt)
        p._bones()
        p.shade.position.y=.006-p.position.y
        p.shade.scale=Vector3(1.,1.,.64)*maxf(.61,1.-p.position.y*.35)
        p.marker.position.y=.009-p.position.y
    if g.whistle_at>=.0 and g.clock>=g.whistle_at:
        g.audio.play_cue("whistle",.76)
        g.whistle_at=-1.
    if sim_dt>0.:g._shoes(_velocity,_air,cycle,sim_dt)
    _velocity=g.human.velocity
    _air=g.human.airborne
    g.impact.trace(g)
