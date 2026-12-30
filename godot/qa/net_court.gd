extends SceneTree
const Court=preload("res://net/court.gd")
var c=Court.new()
var failures:=0
var seq:=0
var used:={}
var seen:={}
var hits:=[{},{}]
var called:=[{},{}]
var previous:=-1

func _initialize()->void:call_deferred("run")

func verify(test:bool,detail:String)->void:
    if not test:
        failures+=1
        print("FAIL ",detail)

func send(pid:int,code:String,arg:=0,x:=.0,z:=.0)->void:
    seq+=1
    c.feed(pid,{"seq":seq,"x":x,"z":z,"sprint":false,"aim":0,"yaw":.0,"pitch":-.129,"act":code,"arg":arg,"rally":c.rally_no})

func play(pid:int)->void:
    var u=c.pilots[pid]
    var id:int=u.uid
    var p=c.athletes[id]
    if c.countdown>.0:return
    if c.phase=="ready" and c.server==id and c.phase_time>.45:
        # Repeated perfect mirror play can alternate side-outs indefinitely.
        if c.score[0]>=6 and c.score[1]>=6 and id>=6:
            seq+=1
            c.feed(pid,{"seq":seq,"x":0.,"z":0.,"sprint":false,"aim":1,"yaw":1.25,"pitch":.3,"act":"alt","arg":0,"rally":c.rally_no})
        else:send(pid,"alt")
    if c.phase!="live":return
    if c.score[0]>=6 and c.score[1]>=6 and id>=6 and c.last_kind=="serve":return
    var flight:int=c.ball.flight_id
    if used.get(pid,-1)==flight or c.clock-c.last_touch_time<.08:return
    if c.cpu.receiver==id:
        var task:String=c.cpu.duty
        if task=="set":send(pid,"route",1)
        var code:String={"dig":"main","dive":"dive","set":"alt","spike":"power"}.get(task,"")
        if code!="":
            send(pid,code)
            if task=="dig":send(pid,"release")
            used[pid]=flight
            called[p.team][task]=int(called[p.team].get(task,0))+1
    elif id in c.cpu.wall and c.cpu.wall_at>c.clock:
        send(pid,"block")
        used[pid]=flight
    elif c.tactics.waiting(c) and c.tactics.hitter==id:
        send(pid,"power")
        used[pid]=flight

func run()->void:
    var args:=OS.get_cmdline_user_args()
    var frame_codec=preload("res://net/frame.gd")
    var vp:=SubViewport.new()
    vp.own_world_3d=true
    vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
    root.add_child(vp)
    vp.add_child(c)
    var members:={1:{"slot":0},2:{"slot":6}}
    if "all" in args:
        members={}
        for i in 12:members[i+1]={"slot":i}
    if "coop" in args:members={1:{"slot":3},2:{"slot":1}}
    var levels:=[99999,99999] if "boost" in args else [37,99999] if "mixed" in args else [0,0]
    c.start(members,5,levels,2 if "red" in args else 1)
    for a in c.athletes:verify(a.jump_level==levels[a.team],"team level not applied")
    c.rng.seed=934257
    await physics_frame
    verify(c.owners.size()==members.size() and c.athletes.size()==12,"player allocation")
    if members.size()==2:
        send(1,"slot",members[2].slot)
        send(2,"slot",members[1].slot)
        c.step(1./120.)
        verify(c.pilots[1].uid==members[1].slot and c.pilots[2].uid==members[2].slot,"no stealing another player")
    for frame in 42000:
        await physics_frame
        for id in members:play(id)
        c.step(1./120.)
        if frame%120==0:
            var packed:PackedByteArray=frame_codec.pack(c)
            verify(not frame_codec.unpack(packed,c.round_no,-1).is_empty(),"court frame invalid")
            verify(c.ball.position.is_finite() and c.clock<348.,"court time and flight valid")
            if failures>2:break
        for ev in c.events:
            if ev.tag=="touch":
                var a=c.athletes[ev.id]
                if a.human:
                    hits[a.team][ev.move]=int(hits[a.team].get(ev.move,0))+1
                if "detail" in args:print("T ",ev.id," ",ev.move," ",ev.at.snappedf(.01)," v ",ev.v.snappedf(.1))
            if ev.tag=="point":print("Point ",c.score," ",c.outcome," time ",snappedf(c.clock,.1))
        c.events.clear()
        if c.phase=="end":break
    print("Contacts ",hits," actions ",called," final ",c.score)
    verify(c.phase=="end" and maxi(c.score[0],c.score[1])>=5 and absi(c.score[0]-c.score[1])>=2,"finish and two-point lead")
    if "all" in args:
        for team in 2:
            verify(hits[team].has("serve") and hits[team].has("dig"),"human serve and pass side "+str(team))
    c.remove_peer(2)
    verify(not c.athletes[members[2].slot].human,"AI takeover")
    print("Failures: ",failures)
    quit(1 if failures else 0)
