extends RefCounted
## Two pre-contact decisions. Aim only sets the same angles as the mouse.
## Defence moves teammates' initial coverage, never the chosen receiver,
## flight, contact window, shot power or the outcome of a point.
const SIDE=["自由瞄准","左路","中路","右路"]
const BLOCK=["前压","均衡","沉底"]
var lane:=0
var shape:=1
var owner:=-1
var serve_pick:=false
var moved:=.0
var last_lane:=0
var selected_shots:=0
var changes:=0
var _guard_flight:=-1
var _base:={}
var _last_direction:=0
var _last_look:={}
var _picked_flight:=-1
var _aimed_flight:=-1
var _motion_flight:=-1
var _horizontal:=.0

func reset()->void:
    shape=1
    changes=0
    selected_shots=0
    _last_direction=0
    _last_look.clear()
    ready()

func ready()->void:
    clear_aim()
    last_lane=0
    _guard_flight=-1
    _picked_flight=-1
    _aimed_flight=-1
    _motion_flight=-1
    _horizontal=.0
    _base.clear()

func clear_aim()->void:
    lane=0
    owner=-1
    serve_pick=false
    moved=.0

func enabled(g)->bool:
    var play:bool=g.mode=="match" or (g.mode=="spike" and g.phase=="live")
    return play and not g.networked and not g.autopilot and not g.paused_play and not g.learning and not g.replaying and g.phase in ["ready","toss","live","dead"]

func attacking(g)->bool:
    if g.phase!="live":return false
    return g.approach_pending() or (g.cpu.receiver==g.active and g.cpu.duty=="spike" and g.cpu.arrival>g.clock-.06)

func can_aim(g)->bool:
    if not enabled(g):return false
    if g.serving():return true
    if g.mode=="match" and g.pass_call and g.tactics.waiting(g) and g.tactics.hitter!=g.active:return false
    return (g.mode=="spike" or g.human.shirt_id!=12) and attacking(g) and not g.tactics.can_select(g)

func can_guard(g)->bool:
    return g.mode=="match" and enabled(g) and (g.phase in ["ready","dead","toss"] or (g.phase=="live" and g.cpu.receiver>=6))

func choose(g,index:int)->bool:
    if index not in range(4) or not can_aim(g):return false
    _aimed_flight=g.ball.flight_id
    if index==0:
        clear_aim()
    else:
        lane=index
        owner=g.active
        serve_pick=g.serving()
        moved=.0
        aim(g)
    return true

func defend(g,index:int)->bool:
    if index not in range(3) or not can_guard(g):return false
    shape=index
    cover(g)
    return true

func wheel(g,dir:int)->bool:
    if can_aim(g):
        return choose(g,posmod((lane if lane!=0 else 2)-1+dir,3)+1)
    if g.tactics.can_select(g):return false
    if can_guard(g):return defend(g,posmod(shape+dir,3))
    return false

func mouse(g,delta:Vector2)->void:
    if g.mode=="match" and g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty=="spike":
        if _motion_flight!=g.ball.flight_id:
            _motion_flight=g.ball.flight_id
            _horizontal=.0
        _horizontal+=delta.x
        if absf(_horizontal)>.018 or g.human.airborne:
            _aimed_flight=g.ball.flight_id
    if lane==0:return
    # Looking up at the incoming first pass does not cancel a called lane.
    if not g.serving() and not (g.focus or g.human.airborne):return
    moved+=delta.length()
    if moved>.018:clear_aim()

func has_aim(g)->bool:
    return lane!=0 or _aimed_flight==g.ball.flight_id

func open_look(g,centre:float)->float:
    # Only the neutral single tap gets an initial sight line. Take one
    # snapshot at the plant, using visible feet, not AI plans or a future
    # trajectory. The mouse can turn away immediately after this frame.
    if g.mode!="match" or not enabled(g) or has_aim(g) or g.mouse_idle<=.78 or not g.follow_ball:return centre
    if _picked_flight==g.ball.flight_id or g.assist.swing.actor>=0 or g.assist.down:return centre
    var from:Vector3=g.cpu.predicted
    if not from.is_finite() or g.cpu.receiver!=g.active or g.cpu.duty!="spike":return centre
    _picked_flight=g.ball.flight_id
    var back:=smoothstep(1.3,3.1,from.z)
    var length:=5.76+back*1.16
    var top:=-INF
    var selected:=centre
    var who:int=g.human.member_id
    var recent:float=_last_look.get(who,20.)
    for lane_x in [-2.62,-1.26,.0,1.26,2.62]:
        var x:=float(lane_x)
        var angle:=atan2(from.x-x,from.z+length)
        if absf(angle)>.71 or absf(centre-angle)>.39:continue
        var space:=1.1
        var room:=3.5
        for index in range(6,12):
            var foot:Vector3=g.athletes[index].position
            if foot.z> -1.64:
                var crossing:=lerpf(from.x,x,(from.z+.16)/(from.z+length))
                space=minf(space,absf(crossing-foot.x)+.36*maxf(.0,-foot.z-.6))
            else:
                room=minf(room,Vector2(x-foot.x,length+foot.z).length())
        var value:=space*.89+room*.21-.25*absf(angle)-.038*absf(x)
        value-=.31*(1.-smoothstep(.0,2.4,absf(x-recent)))
        if value>top:
            top=value
            selected=angle
    return selected

func aim(g)->void:
    if lane==0:return
    if owner!=g.active or not can_aim(g) or g.serving()!=serve_pick:
        clear_aim()
        return
    var x:=float(lane-2)*2.92
    if serve_pick:
        if g.phase=="ready":g.shot_yaw=atan2(g.human.position.x+.245-x,g.human.position.z+6.12)
        else:g.shot_yaw=atan2(g.human.position.x+.245-x,15.51)
        return
    if g.cpu.duty!="spike" or g.cpu.receiver!=g.active:return
    # Sight down a lane from the setter's predicted contact. A sharp
    # cross-court angle has further to travel, so open the wrist a little.
    # Once the swing starts the body and timing are still the player's.
    var at:Vector3=g.cpu.predicted
    var style:String=g.pending_shot_style()
    var tight:=1.-smoothstep(.49,1.32,absf(at.z))
    var power:=style=="power"
    var reach:=lerpf(7.02,4.32 if power else 5.35,tight)
    if style=="tip":
        # A deep, soft cross-court shot needs to clear the block before
        # it can drop. Aim just inside the seam instead of the sideline.
        x*=lerpf(1.,.71,smoothstep(2.,3.,at.z))
        reach=4.52
    var side:=at.x-x
    var distance:=maxf(2.82,reach+at.z)
    var yaw:=clampf(atan2(side,distance),-.82,.82)
    if style=="cut":yaw+=.045
    g.shot_yaw=yaw
    if g.assist.enabled and style=="tip":
        # A drop from the pipe needs a lob over the tape. The short
        # release remains catchable, particularly if the defence steps in.
        g.shot_pitch=lerpf(-.105,.39,smoothstep(.69,2.94,at.z))
        g.shot_pitch+=.055*smoothstep(2.2,5.4,absf(side))*tight
    elif g.assist.enabled:
        var deep:=maxf(.0,at.z-.55)
        var neutral:=clampf(-.16+.066*minf(2.2,deep)+.035*maxf(.0,deep-2.22),-.18,.206)
        var cross:=smoothstep(1.7,5.5,absf(side))
        g.shot_pitch=neutral+cross*tight*(.184 if power else .086)
        g.shot_pitch+=(.032+.031*absf(yaw) if power else .024+.044*absf(yaw))*smoothstep(1.94,3.02,at.z)

func contact(g,ev:Dictionary)->void:
    if not enabled(g):return
    if g.mode=="match" and ev.id==g.active and ev.move in ["spike","tip"] and ev.v.z<-.5:
        # Remember the direction of a real hit, never a cancelled aim.
        _last_look[g.human.member_id]=clampf(ev.at.x+ev.v.x*(ev.at.z+5.8)/(-ev.v.z),-3.,3.)
    if ev.id==owner and lane>0 and ev.move in ["spike","tip","serve"]:
        last_lane=lane
        if ev.move!="serve":
            selected_shots+=1
            if _last_direction!=0 and _last_direction!=lane:changes+=1
            _last_direction=lane
        clear_aim()
    cover(g)

func cover(g)->void:
    if g.phase!="live" or g.cpu.receiver<6 or g.cpu.duty not in ["set","spike"]:return
    if _guard_flight!=g.ball.flight_id:
        _guard_flight=g.ball.flight_id
        _base.clear()
        for p in g.athletes.slice(0,6):
            if p.zone not in [1,5,6] or not g.cpu.support.has(p.uid):continue
            _base[p.uid]=g.cpu.support[p.uid]
    for uid in _base:
        if not g.cpu.support.has(uid) or uid==g.cpu.receiver or uid in g.cpu.wall:continue
        var q:Vector3=_base[uid]
        var middle:bool=g.athletes[uid].zone==6
        if shape==0:
            q.z=maxf(3.28,q.z-(1.37 if middle else 2.03))
            q.x*=.89
        elif shape==2:
            q.z=minf(8.21,q.z+(1.07 if middle else 1.23))
            q.x=clampf(q.x*1.09,-3.85,3.85)
        g.cpu.support[uid]=q
