extends "res://qa/fixture.gd"
## Run twice, host and join. Real clocks, real ENet sockets and independent Jolt scenes.
var n
var host:=false
var port:=37510
var deadline:=0
var seen:={}
var score_line:=[]
var last_uid:=-1
var switches:=0
var frames:=0
var at_end:=[]
var previous:=-1
var fired:={}
var serve_no:=0
var snapshots:=0
var last_round:=0
var gui:=false

func shot(tag:String)->void:
    if not gui:return
    await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    var dest:=ProjectSettings.globalize_path("res://../../").simplify_path().trim_suffix("/")
    if dest.get_file()!=".volley-tools":dest=ProjectSettings.globalize_path("user://")
    var filename:=dest.path_join("net27pair-%s-%s.png"%["host" if host else "guest",tag])
    check(img.save_png(filename)==OK,"write "+filename)

func until(test:Callable,seconds:float)->bool:
    var limit:=Time.get_ticks_msec()+int(seconds*1000)
    while Time.get_ticks_msec()<limit and Time.get_ticks_msec()<deadline:
        await process_frame
        if test.call():return true
    check(false,"waiting at "+n.page+" "+n.message+" "+str([n.levels,n.revision,n.members]))
    return false

func play()->void:
    if n.countdown>0. or n.mirror.rally==0:return
    var id:int=g.active
    var team:int=g.human.team
    if previous!=n.mirror.rally:
        previous=n.mirror.rally
        seen.clear()
    if g.phase=="ready" and g.serving_side==team and g.phase_time>.18:
        if id!=g.server:
            if not seen.has("swapserve"):
                tap(KEY_X)
                seen.swapserve=true
        elif g.phase_time>.62 and not seen.has("serve"):
            click(MOUSE_BUTTON_RIGHT)
            serve_no+=1
            seen.serve=true
        return
    if g.phase!="live":return
    var key:int=g.ball.flight_id
    var age:float=g.clock-g.last_touch_time
    if age<.045 or fired.has(key):return
    var target:int=g.cpu.receiver
    var task:String=g.cpu.duty
    if target>=0 and g.athletes[target].team==team:
        if id!=target and age<.75:
            if not seen.has(key) or g.clock-seen[key]>.2:
                n.action("slot",target)
                seen[key]=g.clock
            return
        if id==target and age>.10:
            fired[key]=true
            if task=="dig":click()
            elif task=="dive":tap(KEY_F)
            elif task=="spike":tap(KEY_E)
            elif task=="set":
                tap(KEY_1 if host else KEY_4)
                click(MOUSE_BUTTON_RIGHT)
    elif g.active in g.cpu.wall and g.cpu.wall_at>g.clock:
        tap(KEY_R)
        fired[key]=true

func stop_pair()->void:
    n.disconnect_all()
    await done()

func run()->void:
    var args:=OS.get_cmdline_user_args()
    host="host" in args
    gui=DisplayServer.get_name()!="headless"
    if args.size()>1:port=int(args[1])
    await setup()
    deadline=Time.get_ticks_msec()+195000
    var start_matches:int=g.matches
    var funds:int=g.growth.available(9)
    tap(KEY_N)
    n=g.online
    n.nickname="青禾" if host else "远山"
    n.pin="0816"
    n.port=port
    if host:
        n.choose("host")
        print("LISTEN ",n.invite," ",port)
        if not await until(func():return n.members.size()==2,22.):
            await stop_pair()
            return
        if not await until(func():return n.can_start(),9.):
            await stop_pair()
            return
        n.apply_level(0,37)
        n.apply_level(1,99999)
        check(not n.can_start(),"invalidate ready on level change")
        if not await until(func():return n.can_start(),10.):
            await stop_pair()
            return
        n.choose("start")
    else:
        n.address="127.0.0.1:"+str(port)
        n.choose("join")
        if not await until(func():return n.page=="room",15.):
            await stop_pair()
            return
        n.choose("ready")
        if not await until(func():return n.levels==[37,99999],9.):
            await stop_pair()
            return
        check(not n.members[n.me].ready,"guest unready after revision")
        n.choose("max")
        check(n.levels==[37,99999],"host controls both sides")
        await shot("room")
        n.choose("ready")
    if not await until(func():return n.page=="play" and n.mirror.rally>0,10.):
        await stop_pair()
        return
    print("BEGIN ",n.round_id," levels ",n.levels," owners ",n.owners," side ",g.human.team)
    check(n.levels==[37,99999] and g.human.jump_level==n.levels[g.human.team],"correct levels")
    check(g.human.position.z>0. and n.owners.size()==2,"camera side + ten bots")
    for i in 12:check(g.athletes[i].jump_level==n.levels[g.athletes[i].team],"teammate training")
    await shot("initial")
    var last_score:=[0,0]
    var last_frame:=-1
    var local_contact:=0
    var saved:=false
    var saved_serve:=false
    var saved_spike:=false
    while n.page=="play" and Time.get_ticks_msec()<deadline:
        await process_frame
        if n.page!="play":break
        if last_frame==n.mirror.tick:continue
        snapshots+=1
        last_frame=n.mirror.tick
        if last_uid!=g.active:
            last_uid=g.active
            switches+=1
        if g.score!=last_score:
            last_score=g.score.duplicate()
            score_line.append(last_score)
            print("POINT ",g.score," ",g.outcome," ",g.last_kind," ",g.last_floor," tick ",last_frame," touches ",n.contacts," own ",n.mine)
        if n.mine>local_contact:
            local_contact=n.mine
            print("CONTACT ",g.last_kind," pos ",g.ball.position.snappedf(.01)," speed ",g.ball.linear_velocity.snappedf(.01)," yaw ",g.shot_yaw," pitch ",g.shot_pitch," team ",g.human.team)
            if g.last_kind=="spike" and not saved_spike:
                saved_spike=true
                await shot("spike")
        if not saved_serve and g.active==g.server and g.phase=="ready" and n.countdown==0.:
            saved_serve=true
            await shot("serve")
        if not saved and g.phase=="live" and g.phase_time>.34:
            saved=true
            await shot("court")
        play()
    print("RESULT ",n.page," ",n.score," rally history ",score_line," touches ",n.contacts," own ",n.mine," snapshots ",snapshots," serve ",serve_no," changes ",switches)
    check(n.page=="end" and maxi(n.score[0],n.score[1])>=5 and absi(n.score[0]-n.score[1])>=2,"completed real match")
    check(switches>1 and n.mine>0 and snapshots>=100,"active participation")
    check(g.matches==start_matches and g.growth.available(9)==funds,"no solo rewards")
    if n.page!="end":
        await stop_pair()
        return
    at_end=n.score.duplicate()
    await shot("result")
    if host:
        print("RULES reset before ",n.members," rev ",n.revision)
        n.choose("base")
        if not await until(func():return n.members.size()==2 and n.can_start(),14.):
            await stop_pair()
            return
        n.choose("start")
    else:
        if not await until(func():return n.levels==[0,0],10.):
            await stop_pair()
            return
        print("RESEAT room before ",n.members," rev ",n.revision)
        n.choose("slot_1")
        if not await until(func():return n.members[n.me].slot==1,6.):
            await stop_pair()
            return
        n.choose("ready")
    if not await until(func():return n.page=="play" and n.round_id==2 and n.mirror.rally==1,10.):
        await stop_pair()
        return
    check(n.owners.has(1) and n.owners.has(3) and n.score==[0,0] and g.serving_side==1 and g.human.jump_level==0,"coop rematch")
    print("REMATCH ",n.owners," level ",n.levels," serving ",g.serving_side)
    if host:
        if await until(func():return n.members.size()==1 and n.owners.size()==1,12.):
            check(n.page=="play" and not n.court.athletes[1].human,"dropout replaced by AI")
            print("AI after dropout ",n.owners)
    else:
        for i in 16:await process_frame
        tap(KEY_ESCAPE)
        n.choose("leave")
        n.choose("confirm_leave")
    n.browse("")
    n.choose("offline")
    check(g.phase=="menu" and not g.networked and g.growth.available(9)==funds,"safe exit")
    await done()
