extends RefCounted
## A called set belongs to a flight, not an athlete's transform. Pin positions,
## tempo and run-up points are chosen off the first pass, before the hands meet it.
const Air=preload("res://air.gd")
const AUTO=0
const FLAT=1
const QUICK=2
const BACK=3
const HIGH=4
const PIPE=5
const NAMES=["自动","平拉开","近体快","背传","高球","后攻"]
const ZONES=[0,4,3,2,4,6]
const SPIN=Vector3(-2.33,1.42,.92)
var scan=preload("res://setter_read.gd").new()
var rhythm=preload("res://set_rhythm.gd").new()
var setter:=-1
var team:=0
var side:=1.
var pass_quality:=1.
var decoy:=-1
var reason:=""
var changed:=false
var _automatic:=false
var _rechecked:=false
var _called_at:=.0
var _voice_at:=-1.
var _spoken:=AUTO
var _initial_pressure:=.0
var _decoy_jumped:=false
var deliveries:=0
var connections:=0
var points:=0
var routes_used:={}
var selected:=AUTO
var route:=AUTO
var hitter:=-1
var target:=Vector3.INF
var duration:=.0
var arc:=PackedVector3Array()
var note:=""
var quick_jump:=-1
var pass_id:=-1
var delivery:=-1
var completed:=false
var used:=AUTO
var actual_time:=.0
var actual_height:=.0
var best_height:=.0
var released_at:=.0
var origin:=Vector3.INF
var runners:={}
var _base_support:={}
var _base_feet:={}
var _base_lanes:={}

func begin(practice:bool)->void:
    selected=FLAT if practice else AUTO
    scan.begin()
    rhythm.begin()
    best_height=.0
    deliveries=0
    connections=0
    points=0
    routes_used.clear()
    reset()

func reset()->void:
    rhythm.clear()
    setter=-1
    team=0
    side=1.
    decoy=-1
    reason=""
    changed=false
    _automatic=false
    _rechecked=false
    _decoy_jumped=false
    _voice_at=-1.
    _spoken=AUTO
    _initial_pressure=.0
    quick_jump=-1
    pass_id=-1
    delivery=-1
    route=AUTO
    used=AUTO
    note=""
    duration=.0
    actual_time=.0
    actual_height=.0
    hitter=-1
    target=Vector3.INF
    origin=Vector3.INF
    completed=false
    arc.clear()
    runners.clear()
    _base_support.clear()
    _base_feet.clear()
    _base_lanes.clear()

func incoming(g)->bool:
    return g.phase=="live" and g.cpu.duty=="set" and g.cpu.receiver==g.active and g.touches==1 and g.last_team==g.human.team

func can_select(g)->bool:
    if g.learning or g.autopilot or g.replaying or g.paused_play:return false
    if g.phase not in ["live","ready","toss","dead"]:return false
    if g.mode=="set":return g.phase in ["ready","dead"] or incoming(g)
    return g.mode=="match" and (g.human.shirt_id in [1,7] or incoming(g)) and not flying(g)

func flying(g)->bool:
    return delivery>=0 and g.phase=="live" and delivery==g.ball.flight_id and g.last_touch==g.active and g.last_kind=="set" and g.cpu.duty=="spike"

func choose(g,index:int)->void:
    if not can_select(g):return
    selected=posmod(index,NAMES.size())
    if incoming(g) and pass_id==g.ball.flight_id:
        _call(g)
    elif g.mode=="set" and g.phase=="ready":
        preview(g)
    else:g.tell("下一次二传  ·  "+NAMES[selected],1.2)

func _contact(code:int,first:Vector3)->Vector3:
    var point:=_local_contact(code,first*side)
    return Vector3(point.x*side,point.y,point.z*side)

func _local_contact(code:int,first:Vector3)->Vector3:
    # Hitting window above the pin, not the hitter's current position. Leave
    # a little more air off the net on a pass that pulls the setter deep.
    var depth:=clampf((first.z-1.68)*.36,.0,.82)
    match code:
        FLAT:return Vector3(-3.59,3.013,.605+depth)
        QUICK:return Vector3(clampf(first.x-1.04,-1.52,.96),3.033,.565+.58*depth)
        BACK:return Vector3(3.49,3.012,.65+depth)
        HIGH:return Vector3(-3.40,2.947,.91+depth)
        PIPE:return Vector3(-.11,2.89,3.09+.52*depth)
    return Vector3.INF

func _window(g)->Vector3:
    var at:Vector3=rhythm.adjust(_contact(route,origin))
    # Resolve the actual hitter at every selection and fallback. XZ stay
    # on the called lane, even when the runner is late or changes course.
    if hitter>=0:at.y=g.athletes[hitter].contact_height(at.y)
    return at

func _tempo(code:int,dist:float,q:float)->float:
    var extra:float=(1.-q)*.083
    match code:
        FLAT:return maxf(.644,.433+dist*.052)+extra
        QUICK:return .374+extra*.63
        BACK:return .726+maxf(.0,dist-2.)*.042+extra
        HIGH:return 1.184+maxf(.0,dist-3.)*.048+extra
        PIPE:return .916+maxf(.0,dist-2.)*.042+extra
    return .0

func _foot(at:Vector3)->Vector3:
    return Vector3(at.x-.25*side,0,at.z+.41*side)

func _pick(g,code:int,first:Vector3,exclude:int=-1)->int:
    var dest:=_foot(_contact(code,first))
    var best:=INF
    var who:=-1
    for p in g.cpu.players(g,team):
        if p.uid in [setter,exclude] or p.shirt_id>=12 or not p.visible:continue
        if (code==PIPE)!=(p.zone in [1,5,6]):continue
        var d:float=Air.horizontal(p.position-dest).length()
        if p.action=="dive":d+=3.
        if p.airborne:d+=1.5
        var role:int=p.shirt_id%6
        if code==QUICK and role in [2,5]:d-=.94
        if code==BACK and role==4:d-=1.26
        if code in [FLAT,HIGH,PIPE] and role in [0,3]:d-=.79
        if d<best:
            who=p.uid
            best=d
    return who

func _project(start:Vector3,v:Vector3,w:Vector3)->void:
    arc.clear()
    for i in 25:
        arc.append(Air.position_after(start,v,w,duration*i/24.))

func _plan(g)->void:
    route=selected
    note=""
    if route==QUICK and (origin.z>2.42 or origin.x<-.75 or origin.x>2.35):
        route=HIGH
        note="一传偏离，改传高球"
    elif route in [FLAT,BACK] and (origin.z>3.05 or (route==BACK and origin.x>2.7)):
        route=HIGH
        note="一传偏离，改传高球"
    hitter=_pick(g,route,origin)
    if hitter<0:
        route=HIGH
        hitter=_pick(g,HIGH,origin)
        note="无人接应，改传高球"
    _preview_route(g)

func _flight_time(dist:float,q:float,first_tempo:bool)->float:
    # The quick decoy may already be airborne before release. A controlled
    # hitter plants on the pass instead and needs the descending branch.
    if route==QUICK:
        if first_tempo:return _tempo(route,dist,q)
        return rhythm.timing(.533+.064*(1.-q))
    return rhythm.timing(_tempo(route,dist,q))

func _preview_route(g)->void:
    target=_window(g)
    duration=_flight_time(Air.horizontal(target-origin).length(),.9,rhythm.current.is_empty())
    if hitter>=0:duration+=g.athletes[hitter].hang_extra
    var spin:=Vector3(SPIN.x*side,SPIN.y,SPIN.z)
    _project(origin,Air.pass_speed(origin,target,duration,spin),spin)

func preview(g)->void:
    reset()
    if selected==AUTO:return
    setter=g.active
    origin=g.human.position+Vector3(0,2.04*g.human.model.scale.y,-.267)
    _plan(g)

func read_pass(g,quality:float=1.)->void:
    if g.mode=="set" and completed:return
    reset()
    if g.learning or g.mode not in ["set","match"]:return
    if g.mode=="set" and (not incoming(g) or g.autopilot):return
    if g.cpu.duty!="set" or g.cpu.receiver<0 or g.touches!=1:return
    setter=g.cpu.receiver
    team=g.athletes[setter].team
    if team!=g.last_team:return
    side=g.athletes[setter].side
    pass_id=g.ball.flight_id
    pass_quality=quality
    origin=g.cpu.predicted
    # Show the defense the first pass, never the other team's call.
    if g.mode=="match" or g.set_defense:
        var shade:float=[.52,-.71,.0,1.42,-1.33,.82,-.42,.0][g.attempts%8] if g.mode=="set" else clampf(origin.x*.17,-.54,.54)
        for blocker in g.cpu.players(g,1-team):
            if blocker.zone not in [2,3,4]:continue
            var base:Vector3=g.POSITIONS[blocker.zone-1]*blocker.side
            base.x+=shade*(1. if blocker.zone==3 else .59)
            base.z=-.71*side
            g.cpu.support[blocker.uid]=base
    _base_support=g.cpu.support.duplicate()
    _base_feet=g.cpu.routes.feet.duplicate()
    _base_lanes=g.cpu.routes.lanes.duplicate()
    _call(g)

func _run(g,who:int,code:int)->void:
    if who<0:return
    var dest:=_foot(target if who==hitter else _contact(code,origin))
    g.cpu.routes.feet[who]=dest
    g.cpu.routes.lanes[who]=ZONES[code]
    runners[who]=code
    # A quick needs a planted approach by release. Leave a longer final
    # stride for a high set. Other attackers show an approach as cover.
    var stride:float=[.0,.38,.11,.42,.86,.62][code]
    if who==hitter and code==FLAT:
        # Time spent in the air doesn't buy a longer approach. A high
        # jumper must plant earlier even if the set itself lasts longer.
        var approach:float=duration-g.athletes[who].hang_extra
        stride=lerpf(.22,.38,smoothstep(.66,.76,approach))
    g.cpu.support[who]=dest+Vector3(0,0,stride*side)

func _restore_routes(g)->void:
    rhythm.clear()
    g.cpu.support=_base_support.duplicate()
    g.cpu.routes.feet=_base_feet.duplicate()
    g.cpu.routes.lanes=_base_lanes.duplicate()
    runners.clear()
    decoy=-1

func _middle_committed(g)->bool:
    # A runner who has already planted for another call cannot step
    # aside in midair. Keep that play when a last-second change to the
    # left pin would send a flat ball through the quick runner.
    if g.mode!="match" or route in [AUTO,FLAT] or not waiting(g):return false
    var start:=Air.horizontal(origin)
    var end:=Air.horizontal(_contact(FLAT,origin))
    # Scrolling through other calls can replace the runner table after
    # takeoff. Test the actual front row even if their new role changed.
    for p in g.cpu.players(g,team):
        if p.uid==setter or not p.visible or p.zone not in [2,3,4]:continue
        if not p.airborne and p.prep<.0:continue
        var foot:=Air.horizontal(p.position)
        var near:=Geometry3D.get_closest_point_to_segment(foot,start,end)
        if foot.distance_squared_to(near)<.60*.60:return true
    return false

func _call(g)->void:
    # Changing a call replaces running destinations only. A setter cannot
    # change a live set or give a player a second jump.
    var old:=Vector2i(route,hitter)
    var automatic:bool=g.mode=="match" and (not g.athletes[setter].human or selected==AUTO)
    var choice:Dictionary={}
    if automatic:
        var request:int=g.requested_runner(team)
        var options:Array=scan.options(g,self,request)
        if options.is_empty():return
        choice=rhythm.outlet(g,self,options[0])
    if (choice.route if automatic else selected)==FLAT and _middle_committed(g):
        # Preserve all same-flight assignments and the spoken call. A
        # manual selection remains armed for the next first pass.
        _rechecked=true
        note="已起跳，本球继续"+NAMES[route]
        reason="掩护已起跳"
        if team==0:g.tell(note,.98)
        return
    _restore_routes(g)
    _automatic=automatic
    if _automatic:
        _select(g,choice)
    elif selected==AUTO:
        hitter=-1
        route=AUTO
        note=""
        target=Vector3.INF
        duration=.0
        arc.clear()
        return
    else:
        _plan(g)
        reason="手动选线" if note=="" else "一传不到位"
    _formation(g)
    if g.mode=="match" and (old!=Vector2i(route,hitter) or note!=""):
        _announce(g,old.y>=0 or note!="")

func _select(g,choice:Dictionary)->void:
    hitter=choice.who
    route=choice.route
    reason=choice.reason
    note=""
    _initial_pressure=choice.pressure
    route=rhythm.choose(g,self)
    if route!=choice.route and reason!="响应要球":
        reason="等攻手到位" if route==HIGH else "就近调整"
    _preview_route(g)

func _formation(g)->void:
    _run(g,hitter,route)
    var show:int=QUICK if route in [FLAT,HIGH,PIPE] else FLAT
    var spare:=_pick(g,show,origin,hitter)
    _run(g,spare,show)
    if route!=PIPE:_run(g,_pick(g,PIPE,origin),PIPE)
    else:_run(g,_pick(g,FLAT,origin,spare),FLAT)
    for p in g.cpu.players(g,team):
        if p.uid==setter or p.uid in runners or not p.visible:continue
        if p.zone in [2,3,4]:_run(g,p.uid,BACK if route!=BACK else QUICK)
        elif g.cpu.support.has(p.uid):
            g.cpu.support[p.uid]=g.POSITIONS[p.zone-1]*side
    if g.mode=="match":
        if route!=HIGH and pass_quality>.54:
            decoy=spare
            for id in runners:
                if id!=hitter and runners[id]==QUICK:decoy=id
        if route==FLAT and decoy>=0 and runners.get(decoy)==QUICK:_flat_screen(g)
        if route==HIGH and spare>=0:
            # The middle stays down to cover a blocked adjustment ball.
            g.cpu.support[spare]=Vector3(-1.75,0,2.04)*side

# A flat set passes the quick runner at about head height just as the
# screen jumps. Plant on one side of the passing lane, in team coordinates.
# Only move the decoy's approach. The live hitter and set stay on the pin.
func _flat_screen(g)->void:
    var at:Vector3=g.cpu.support[decoy]*side
    var start:=Air.horizontal(origin)*side
    var end:=Air.horizontal(target)*side
    if start.x-at.x<.84:
        # A pass chased towards the left antenna leaves no room between
        # the setter and the middle. Show the quick behind the setter.
        at.x=maxf(at.x,start.x+.99)
    else:
        var slope:float=(end.z-start.z)/(end.x-start.x)
        var lane:float=start.z+(at.x-start.x)*slope
        var room:float=.74*sqrt(1.+slope*slope)
        # Stay on the net side of a deep pass if there is room to land.
        if lane-room>=.64:at.z=minf(at.z,lane-room)
        else:at.z=maxf(at.z,lane+room)
    g.cpu.support[decoy]=at*side
    g.cpu.routes.feet[decoy]=at*side

func _screen_can_jump(p,eta:float)->bool:
    # Include braking and residual horizontal take-off momentum. Recheck
    # against the actual approach, since a late call or a teammate may
    # prevent a runner from reaching the agreed spot in time.
    var start:=Air.horizontal(origin)
    var end:=Air.horizontal(target)
    var feet:=Air.horizontal(p.position)
    var nearest:=Geometry3D.get_closest_point_to_segment(feet,start,end)
    if feet.distance_squared_to(nearest)<.60*.60:return false
    var across:float=duration*start.distance_to(nearest)/maxf(.01,start.distance_to(end))
    var travel:float=.052+maxf(.0,eta+across-p.JUMP_PREP)*p.launch_fraction()
    var drift:=feet+Air.horizontal(p.velocity)*travel
    if feet.distance_squared_to(drift)<.000001:return true
    var close:=Geometry3D.get_closest_points_between_segments(feet,drift,start,end)
    return close[0].distance_squared_to(close[1])>=.60*.60

func _announce(g,revised:bool)->void:
    changed=revised
    _called_at=g.clock
    if team!=0 and not g.networked:return
    # Allow an immediate key change / request to replace the first syllable.
    # Only the final play after scrolling is spoken. Never queue old calls.
    _voice_at=g.clock+minf(.14,maxf(.0,g.cpu.arrival-g.clock-.34))

func waiting(g)->bool:
    return setter>=0 and g.phase=="live" and pass_id==g.ball.flight_id and g.cpu.duty=="set" and g.cpu.receiver==setter and g.last_team==team and g.touches==1

func request_ball(g)->void:
    if team!=g.human.team or g.autopilot or g.active==setter or not _automatic or not waiting(g):return
    _rechecked=true
    if hitter==g.active:return
    _call(g)

func tick(g)->void:
    if g.mode!="match" or not waiting(g) or hitter<0:return
    var left:float=g.cpu.arrival-g.clock
    # One early second look. Only a clearly closing block justifies switching
    # to another runner, and only to a lane that is already being shown.
    if _automatic and not _rechecked and g.clock-_called_at>=.38 and left>=.52:
        _rechecked=true
        if g.requested_runner(team)<0:_read_shift(g)
    if _voice_at>=.0 and g.clock>=_voice_at:
        _voice_at=-1.
        if left>.08:_speak(g)

func _speak(g)->void:
    if g.mode!="match" or (team!=0 and not g.networked) or _spoken==route:return
    _spoken=route
    g.emit_event("play_call",{"route":route,"setter":setter,"hitter":hitter})

func _read_shift(g)->void:
    var picks:Array=scan.options(g,self)
    var current:={}
    var alternate:={}
    for item in picks:
        if item.who==hitter and item.route==route:current=item
        elif item.who!=hitter and runners.get(item.who)==item.route and alternate.is_empty():alternate=item
    if current.is_empty() or alternate.is_empty():return
    if current.pressure<_initial_pressure+.55 or current.pressure<1.02:return
    if alternate.score<current.score+.53 or alternate.pressure+.55>current.pressure:return
    _restore_routes(g)
    _select(g,alternate)
    reason="避开并拦"
    _formation(g)
    _announce(g,true)

func in_flight(g)->bool:
    return delivery>=0 and g.phase=="live" and delivery==g.ball.flight_id and g.last_touch==setter and g.last_kind=="set" and g.cpu.duty=="spike"

func rhythm_label(g)->String:
    if g.mode!="match" or g.networked or g.autopilot or g.learning or g.replaying or g.paused_play:return ""
    if team!=0 or hitter!=g.active or setter<0 or route==AUTO:return ""
    if not waiting(g) and not in_flight(g):return ""
    return NAMES[route] if rhythm.current.is_empty() else rhythm.current[0]

func call_hud(g)->Dictionary:
    if g.mode!="match" or team!=0 or setter<0 or hitter<0 or route==AUTO:return {}
    if g.learning or g.replaying or g.paused_play:return {}
    var running:=waiting(g)
    if not running and not in_flight(g):return {}
    return {"setter":setter,"hitter":hitter,"route":route,"reason":reason,"changed":changed,
        "stage":"run" if running else "flight","decoy":decoy,"age":g.clock-_called_at,"foot":_foot(target)}

func first_tempo(g,p,eta:float)->void:
    if g.mode=="match" and p.uid==decoy and runners.get(decoy)==QUICK:
        # A real middle approach: sell a short quick with the plant and jump.
        # Only an observed takeoff can draw the opposing middle toward it.
        if _decoy_jumped or eta>.19 or eta<.04 or p.fatigue()>.73:return
        if Air.horizontal(p.position-g.cpu.routes.feet[p.uid]).length()>.53:return
        if Air.horizontal(g.athletes[setter].position-g.cpu.stance).length()>1.15:return
        if route==FLAT and not _screen_can_jump(p,eta):return
        if not p.jump(false,false,.05):return
        _decoy_jumped=true
        var middle=g.zone_player(1-team,3)
        if not middle.human and g.cpu.support.has(middle.uid) and absf(middle.position.x-p.position.x)<2.8:
            var shade:Vector3=g.cpu.support[middle.uid]
            shade.x=lerpf(shade.x,p.position.x,.74)
            g.cpu.support[middle.uid]=shade
        return
    if route!=QUICK or p.uid!=hitter or quick_jump>=0 or eta>.103 or eta<-.01:return
    if g.athletes[setter].action!="set" or pass_id!=g.ball.flight_id:return
    if Air.horizontal(p.position-_foot(target)).length()>.56:return
    # Commit on the setter's raised hands, before the ball leaves them.
    # Any later change of call cannot bring the runner down again.
    if p.jump(false,false,.137):
        quick_jump=p.uid
        p.attack.read_set(p.to_local(target))

func meet_on_rise(g,who:int)->bool:
    return who>=0 and quick_jump==who and route==QUICK and hitter==who and g.last_kind=="set" and g.last_touch==setter and g.touches==2

func called(g,p,kind:String)->bool:
    return kind=="set" and p.uid==setter and route!=AUTO and pass_id==g.ball.flight_id and hitter>=0

func release(g,q:float)->Array:
    var start:Vector3=g.ball.position
    var passer=g.athletes[setter]
    var gap:=Air.horizontal(_foot(target)-g.athletes[hitter].position).length()
    var run_time:=maxf(.0,duration-.40-g.athletes[hitter].hang_extra)
    # A late switch cannot make a runner teleport. Keep the left pin high
    # when the quick has no time, or the setter has to lunge for the ball.
    var late:=gap>.82+run_time*5.5
    if (route!=HIGH and (late or q<.43)) or (late and not rhythm.current.is_empty()):
        rhythm.clear()
        note="跑位未到，改传高球" if q>=.43 else "调整传球，改传高球"
        route=HIGH
        var alternate:=_pick(g,HIGH,origin)
        if alternate>=0:hitter=alternate
        if g.mode=="match":
            reason="等攻手到位" if q>=.43 else "调整传球"
            changed=true
            decoy=-1
            _called_at=g.clock
    # A late manual change may have arrived after the last spoken cue.
    # Resolve the actual route first, including any emergency high ball.
    _speak(g)
    target=_window(g)
    var scatter:float=(.03+.245*(1.-q))*passer.set_scatter
    if g.cpu.tour_rank>=0. and team==1:scatter*=1.32-.31*g.cpu.tour_rank
    target+=Vector3(g.rng.randf_range(-scatter,scatter),0,g.rng.randf_range(-scatter,scatter))
    duration=_flight_time(Air.horizontal(target-start).length(),q,quick_jump==hitter)
    duration+=g.athletes[hitter].hang_extra
    var spin:=Vector3(SPIN.x*side,SPIN.y,SPIN.z)
    var v:Vector3=Air.pass_speed(start,target,duration,spin)+Air.horizontal(passer.velocity)*.031*passer.set_scatter
    g.cpu.set_release=target
    return [v,spin]

func launched(g,who:int,v:Vector3,w:Vector3)->void:
    if g.learning or g.mode not in ["set","match"]:return
    if not g.autopilot and g.last_touch==g.active:deliveries+=1
    hitter=who
    delivery=g.ball.flight_id
    released_at=g.clock
    completed=false
    used=route if pass_id>=0 and g.last_touch==setter else AUTO
    if g.mode=="match" and used!=AUTO:
        scan.record(team,used,who)
        rhythm.commit(g.athletes[who])
    target=g.cpu.predicted
    duration=maxf(.0,g.cpu.arrival-g.clock)
    _project(g.ball.position,v,w)

func finish(g,p)->void:
    if g.autopilot or delivery<0 or completed or hitter!=p.uid or not g.player_contact() or g.last_kind!="set":return
    if not p.airborne or p.shirt_id>=12 or (p.zone in [1,5,6] and p.takeoff.z<3.):return
    completed=true
    connections+=1
    routes_used[used]=int(routes_used.get(used,0))+1
    actual_time=g.clock-released_at
    actual_height=g.ball.position.y
    best_height=maxf(best_height,actual_height)

func direct_point(g)->bool:
    return completed and g.last_touch==hitter and g.last_kind in ["spike","tip"] and is_equal_approx(g.last_touch_time,released_at+actual_time) and g.winner==0

func record_point(g)->void:
    if direct_point(g):points+=1

func key_guide(g)->String:
    var labels:=PackedStringArray()
    for i in [1,2,3,4,5,0]:
        if g.bindings.codes.find_key(KEY_0+i)!=null:
            return "滚轮切换  ·  平拉开 / 近体快 / 背传 / 高球 / 后攻 / 自动"
        labels.append("%d %s"%[i,NAMES[i]])
    return "     ".join(labels)

func hud(g)->Dictionary:
    if g.learning or g.autopilot or g.replaying or g.paused_play or g.mode not in ["set","match"]:return {}
    var ready:bool=g.mode=="set" and g.phase=="ready"
    var fly:=flying(g)
    if not ready and not fly and not incoming(g):return {}
    var keys:=[]
    for i in 6:keys.append("" if g.bindings.codes.find_key(KEY_0+i)!=null else str(i))
    var queued:bool=not ready and not fly and (g.assist.performed or g.assist.strike!="" or g.human.action=="set")
    var msg:=note
    if msg=="":
        if ready:msg="右键开始" if g.assist.enabled else "右键喂球，再掐点传球"
        elif fly:msg="队友助跑"
        elif not g.assist.enabled:
            var eta:float=g.cpu.arrival-g.clock
            msg="正在出手" if queued else ("来球已过" if eta<=0. else ("现在传球！" if eta<.19 else "还剩 %.2f 秒"%eta))
        elif queued:msg="已准备传球"
        else:msg="右键准备传球"
    return {"stage":"ready" if ready else ("flight" if fly else "incoming"),"selected":selected,"route":route,"hitter":hitter,
        "target":target,"path":arc,"time":duration,"note":msg,"queued":queued,"keys":keys}
