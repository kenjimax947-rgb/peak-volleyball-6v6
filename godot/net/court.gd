extends "res://rally.gd"
## One isolated Jolt world runs on the host. All peers, including the host,
## submit controls. A peer never supplies a ball impulse or a player position.
const Assist=preload("res://assistance.gd")
const ACTIONS=["main","alt","jump","block","power","cut","call","dive","release","switch","route","assist","slot","neutral"]
const START_DELAY:=2.35
const SERVE_LIMIT:=8.
const RED=PI

class Pilot:
    var peer:=0
    var uid:=0
    var stick:=Vector3.ZERO
    var sprint:=false
    var idle:=1.0
    var last_input:=0
    var yaw:=0.
    var pitch:=-.129
    var rhythm:=""
    var help=Assist.new()
    var route:=0
    var events:Array=[]
    var last_action:=-1
    var sequence:=-1
    var aim_revision:=0
    var intent:=""
    var message:=""
    var until:=.0
    var switched_at:=-1.
    var pressed:=false
    func reset(face:float)->void:
        stick=Vector3.ZERO
        sprint=false
        yaw=face
        pitch=-.129
        rhythm=""
        idle=1.
        help.clear()
        pressed=false
        intent=""
        message=""
        events.clear()

var pilots:Dictionary={}
var owners:Dictionary={}
var asking:=[-1,-1]
var levels:=[0,0]
var countdown:=0.
var assist=Assist.new()
var control=SelfGuide.new()
var mouse_idle:=0.
var follow_ball:=true
var round_no:=0
var rally_no:=0
var pace_scale:=1.
var local_tick:=0
var _current:Pilot
var _step_time:=.0

class SelfGuide:
    func guiding(g)->bool:
        return g.cpu.receiver==g.active or g.active in g.cpu.wall or g.approach_pending()

func start(members:Dictionary,points:int,team_levels:Array,number:int)->void:
    networked=true
    set_physics_process(false)
    if not fully_ready:setup_world(false,Time.get_ticks_usec())
    pilots.clear()
    owners.clear()
    for key in members:
        var u:=Pilot.new()
        u.peer=key
        u.uid=members[key].slot
        pilots[key]=u
        owners[u.uid]=u
    levels=team_levels.duplicate()
    goal=points
    round_no=number
    rally_no=0
    begin(9,"match",1)
    countdown=START_DELAY
    pace_scale=1.

func lineup()->void:
    asking=[-1,-1]
    rally_no+=1
    if rally_no==1:serving_side=(round_no-1)%2
    super.lineup()
    for u in pilots.values():
        var p=athletes[u.uid]
        u.reset(.0 if p.team==0 else RED)
        if p.uid==server:u.yaw+=atan2(p.position.x*p.side,15.)
    _adopt(server)

func _assign_players()->void:
    field_starters=roster.starters.duplicate()
    for p in athletes:
        p.zone=reception.zone_of(p.uid,rotations[p.team])
        p.human=owners.has(p.uid)
        # Seats stay owned when the serving middle gives way to the libero.
        var cover:bool=reception.relieved(p.uid,p.zone,p.team==serving_side)
        p.outfit(12+p.team if cover else p.uid)
        var lv:int=levels[p.team]
        p.set_training(lv,lv,lv,lv,lv,lv,lv,lv)
        p.manual_timing=p.human and owners[p.uid].help.normal

func requested_runner(team:int)->int:
    return asking[team]

func approach_pending()->bool:
    return phase=="live" and cpu.prepares_attack and cpu.receiver>=0 and athletes[cpu.receiver].team==human.team and cpu.receiver!=active and cpu.routes.feet.has(active)

func serving()->bool:
    return server==active and phase in ["ready","toss"]

func tell(line:String,seconds:float=.64)->void:
    if _current!=null:
        _current.message=line
        _current.until=clock+seconds

func _adopt(uid:int)->void:
    active=uid
    human=athletes[uid]
    jersey=human.number()
    _current=owners.get(uid)
    shot_yaw=.0 if human.team==0 else RED
    shot_pitch=-.129
    strike_timing=""
    platform_align=false
    manual_dir=Vector3.ZERO
    pass_call=asking[human.team]==active
    if _current:
        assist=_current.help
        shot_yaw=_current.yaw
        shot_pitch=_current.pitch
        strike_timing=_current.rhythm
        mouse_idle=_current.idle
        manual_dir=_current.stick*human.side
        human.sprinting=_current.sprint
        if human.free_to_act() and not human.blocking:human.manual_timing=assist.normal

func _capture(u:Pilot)->void:
    u.yaw=shot_yaw
    u.pitch=shot_pitch
    u.rhythm=strike_timing
    u.idle=mouse_idle

func command(key:String)->bool:
    if key=="call":
        if jersey in [15,18] or serving() or phase not in ["ready","live","toss"]:return false
        asking[human.team]=active
        pass_call=true
        tactics.request_ball(self)
        tell("已向二传要球")
        return true
    return super.command(key)

func _resolve(hit:Dictionary)->void:
    _adopt(hit.id)
    var old_flight:int=ball.flight_id
    # Only the currently assigned setter can choose that team's tactics.
    if touches==0 or last_team!=human.team or last_crossed:tactics.selected=0
    super._resolve(hit)
    if old_flight==ball.flight_id:return
    if tactics.waiting(self) and owners.has(tactics.setter):
        var wanted:int=owners[tactics.setter].route
        if wanted!=tactics.selected:
            tactics.selected=wanted
            tactics._call(self)
    if last_kind=="set" or touches>=2:asking[last_team]=-1

func _drive_humans()->void:
    for u in pilots.values():
        _adopt(u.uid)
        var p=human
        u.idle+=_step_time
        mouse_idle=u.idle
        assist.tick(self)
        p.move_dir=manual_dir if phase in ["ready","live","toss"] and not serving() else Vector3.ZERO
        if serving() and phase=="ready":
            p.move_dir=Vector3(manual_dir.x,0.,0.)
            p.speed_limit=4.87*p.speed_factor()
        else:p.speed_limit=p.run_pace()
        if phase!="toss" and not serving() and p.action!="dive" and not platform_align:p.facing=shot_yaw
        if serving():p.position.x=clampf(p.position.x,-4.25,4.25)
        _capture(u)

func _vacate(u:Pilot)->void:
    var p=athletes[u.uid]
    p.human=false
    p.manual_timing=false
    p.guided_step=false
    p.sprinting=false
    if server==p.uid:holding=false
    if asking[p.team]==p.uid:asking[p.team]=-1
    owners.erase(u.uid)
    u.help.clear()
    if cpu.receiver==p.uid and cpu.duty=="set":
        cpu.stance=Air.horizontal(cpu.predicted)+Vector3(.0,.0,.267*p.side)

func remove_peer(peer:int)->void:
    if not pilots.has(peer):return
    _vacate(pilots[peer])
    pilots.erase(peer)

func suggested(uid:int)->int:
    var team:int=athletes[uid].team
    var desired:=[]
    if phase=="ready" and serving_side==team:
        if uid==server:return -1
        if not owners.has(server):return server
    if phase=="live":
        if cpu.receiver>=0 and athletes[cpu.receiver].team==team and cpu.arrival>=clock-.05:
            if tactics.waiting(self) and tactics.hitter>=0:desired.append(tactics.hitter)
            desired.append(cpu.receiver)
        if cpu.wall_at>clock:desired.append_array(cpu.wall)
    if phase=="live" and not desired.is_empty():
        for target in desired:
            if target>=0 and athletes[target].team==team and not owners.has(target):return target
        if uid in desired:return -1
    var zone:int=athletes[uid].zone
    for i in [6,3,4,2,1,5]:
        if i==zone:continue
        var pick:int=zone_player(team,i).uid
        if not owners.has(pick):return pick
    return -1

func _swap(u:Pilot,target:int)->bool:
    if target==u.uid or target<0 or target>=12 or owners.has(target) or athletes[target].team!=athletes[u.uid].team:return false
    if phase=="toss" and server in [target,u.uid]:return false
    if clock-u.switched_at<.13:return false
    _vacate(u)
    u.uid=target
    owners[target]=u
    var p=athletes[target]
    p.human=true
    u.switched_at=clock
    u.yaw=.0 if p.team==0 else RED
    if p.uid==server and phase=="ready":u.yaw+=atan2(p.position.x*p.side,15.)
    u.pitch=-.129
    u.idle=1.
    u.rhythm=""
    _adopt(u.uid)
    tell("接管  "+p.title(),.75)
    return true

func feed(peer:int,packet:Dictionary)->void:
    if not pilots.has(peer) or phase=="end":return
    var u:Pilot=pilots[peer]
    if packet.rally!=rally_no or packet.get("uid",u.uid)!=u.uid:return
    if packet.seq>u.sequence:
        u.sequence=packet.seq
        u.last_input=Time.get_ticks_msec()
        u.stick=Vector3(packet.x,.0,packet.z).limit_length(1.)
        u.sprint=packet.sprint
        if packet.aim>u.aim_revision:
            u.aim_revision=packet.aim
            u.yaw=wrapf(packet.yaw+(.0 if u.uid<6 else RED),-PI,PI)
            u.pitch=packet.pitch
            u.idle=.0
    if packet.act=="" or packet.seq<=u.last_action:return
    u.last_action=packet.seq
    if u.events.size()<12:u.events.append([packet.act,packet.arg,u.uid])

func _act(u:Pilot,act:String,arg:int)->void:
    _adopt(u.uid)
    if act=="neutral":
        u.stick=Vector3.ZERO
        u.sprint=false
        assist.clear()
        if serving():release()
    elif act=="release":
        assist.release()
        if serving():release()
    elif act=="assist":assist.choose(arg)
    elif act=="switch" or act=="slot":
        var target:=suggested(u.uid) if act=="switch" else arg
        if not _swap(u,target):tell("这球你来" if target<0 else "该球员暂不可接管",.66)
        return
    elif act=="route":
        u.route=arg
        if tactics.incoming(self):tactics.choose(self,arg)
        tell("二传  ·  "+tactics.NAMES[arg],.68)
    elif countdown<=.0 and phase!="dead":
        if act=="call":command(act)
        else:assist.press(self,act)
    _capture(u)

func step(dt:float)->void:
    if phase=="end":return
    local_tick+=1
    _step_time=dt
    var now:=Time.get_ticks_msec()
    for u in pilots.values():
        if now-u.last_input>480:
            u.stick=Vector3.ZERO
            u.sprint=false
            u.help.release()
            if server==u.uid:release()
        for ev in u.events:
            if ev[2]==u.uid:_act(u,ev[0],ev[1])
        u.events.clear()
    if countdown>.0:
        countdown=maxf(.0,countdown-dt)
        return
    if phase=="ready" and phase_time>SERVE_LIMIT and athletes[server].human:
        _adopt(server)
        toss("float")
    super._physics_process(dt)
    pace_scale=1.
    if phase=="live" and cpu.receiver>=0 and owners.has(cpu.receiver):
        var p=athletes[cpu.receiver]
        var left:float=cpu.arrival-clock
        if cpu.duty=="spike" and p.airborne and not p.contact_used and left>.015 and left<.345:
            pace_scale=lerpf(1.,.54,smoothstep(.018,.107,left))
        elif cpu.duty in ["dig","dive","set"] and left>.035 and left<.48:pace_scale=.79
