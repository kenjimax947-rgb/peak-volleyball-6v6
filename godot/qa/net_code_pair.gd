extends "res://qa/net_pair.gd"
## Two processes, same fresh local exchange file. Add quick on both for a single point.
## -- host exchange=C:/path/pair.txt [quick]
## -- exchange=C:/path/pair.txt [quick]   or   -- code=... [quick]

var exchange:=""
var expected_code:=""
var quick:=false

func valid_code(value:String)->bool:
    var groups:=value.split("-")
    return groups.size()==3 and groups[0].length()==4 and groups[1].length()==4 and groups[2].length()==4

func wait_for(stage:String,test:Callable,seconds:=15)->bool:
    var limit:=mini(deadline,Time.get_ticks_msec()+seconds*1000)
    while Time.get_ticks_msec()<limit:
        if test.call():return true
        if n.page=="browse" and stage!="exchange" and n.message!="":
            check(false,"%s returned to lobby: %s"%[stage,n.message])
            return false
        await process_frame
    check(false,"%s timeout page=%s peers=%d round=%d status=%s"%[stage,n.page,n.members.size(),n.round_id,n.stage])
    return false

func read_code()->bool:
    if not FileAccess.file_exists(exchange):return false
    var file:=FileAccess.open(exchange,FileAccess.READ)
    if file==null:return false
    expected_code=file.get_as_text().strip_edges()
    return valid_code(expected_code)

func connect_room()->bool:
    n.choose("wan")
    n.nickname="青禾" if host else "远山"
    n.pin="0816"
    if host:
        n.choose("host")
        if not await wait_for("create",func():return n.page=="room" and n.invite!="",60):return false
        expected_code=n.invite
        if not valid_code(expected_code):
            check(false,"expected WAN room code in 4-4-4 format")
            return false
        var file:=FileAccess.open(exchange,FileAccess.WRITE)
        if file==null:
            check(false,"cannot write exchange file")
            return false
        file.store_line(expected_code)
        file.close()
        print("WAN CREATED code withheld")
    else:
        if expected_code=="" and not await wait_for("exchange",read_code,60):return false
        n.code=expected_code
        n.choose("join")
    if not await wait_for("pair",func():return n.page=="room" and n.members.size()==2 and n.members.has(n.me),60):return false
    check(n.invite==expected_code and n.hosting==host,"room code and role")
    print("WAN PAIRED role=", "host" if host else "guest"," code_match=",n.invite==expected_code)
    return failures==0

func pair_ready()->bool:
    return n.members.size()==2 and n.can_start()

func start_round()->bool:
    if host:
        if not await wait_for("initial ready",pair_ready):return false
        n.apply_level(0,37)
        n.apply_level(1,99999)
        check(not n.can_start(),"rule revision clears ready")
        if not await wait_for("ready after revision",pair_ready):return false
        n.choose("start")
    else:
        n.choose("slot_7")
        if not await wait_for("change seat",func():return n.members.get(n.me,{}).get("slot")==7):return false
        n.choose("ready")
        if not await wait_for("host levels",func():return n.levels==[37,99999]):return false
        check(not n.members[n.me].ready,"guest readiness reset")
        n.choose("max")
        check(n.levels==[37,99999],"guest cannot edit levels")
        n.choose("ready")
    if not await wait_for("first frame",func():return n.page=="play" and n.mirror.rally>0):return false
    # The host may already have switched from slot 3 to 4 by the time the
    # first remote snapshot arrives. Verify both the chosen roster and the
    # identities in the authoritative court, allowing this specific move.
    var visitor:int=n.owners.get(7,0)
    check(n.members.get(1,{}).get("slot")==3 and n.members.get(visitor,{}).get("slot")==7,"selected lineup")
    check(n.owners.size()==2 and visitor>1 and (n.owners.get(3)==1 or (not host and n.owners.get(4)==1)),"seats applied")
    check(n.levels==[37,99999] and n.goal==5,"host rules applied")
    for athlete in g.athletes:
        check(athlete.jump_level==n.levels[athlete.team],"court training")
    var target:=4 if host else 9
    n.action("slot",target)
    if not await wait_for("input reflected in frame",func():return g.active==target and n.owners.get(target)==n.me):return false
    print("WAN START levels=",n.levels," switched=",g.active)
    return failures==0

func first_match()->bool:
    var tick:=-1
    var moving:=false
    var points:=0
    while n.page=="play" and Time.get_ticks_msec()<deadline:
        await process_frame
        if n.page!="play":break
        if n.mirror.tick==tick:continue
        tick=n.mirror.tick
        snapshots+=1
        if not moving and g.phase=="live" and g.ball.visible and g.ball.position.is_finite() and g.ball.linear_velocity.length()>.1:
            moving=true
            await shot("wan-court")
        if g.score[0]+g.score[1]>points:
            points=g.score[0]+g.score[1]
            print("WAN POINT ",g.score," tick=",tick," path=",n.via)
            if quick:break
        play()
    print("WAN RESULT ",n.page," score=",n.score," frames=",snapshots," own_contacts=",n.mine)
    check(moving and snapshots>1 and points>0,"moving ball frames and score")
    if quick:
        check(n.page=="play","first point before leaving")
    else:
        check(n.page=="end" and maxi(n.score[0],n.score[1])>=5 and absi(n.score[0]-n.score[1])>=2,"match settlement")
        check(n.mine>0,"local player touched ball")
    return failures==0

func rematch()->bool:
    if host:
        n.choose("base")
        if not await wait_for("rematch ready",pair_ready):return false
        n.choose("start")
    else:
        if not await wait_for("reset levels",func():return n.levels==[0,0]):return false
        n.choose("slot_1")
        if not await wait_for("coop seat",func():return n.members.get(n.me,{}).get("slot")==1):return false
        n.choose("ready")
    if not await wait_for("rematch",func():return n.page=="play" and n.round_id==2 and n.mirror.rally==1):return false
    check(n.owners.has(1) and n.owners.has(3) and n.score==[0,0] and g.serving_side==1 and g.human.jump_level==0,"coop rematch")
    print("WAN REMATCH owners=",n.owners)
    return failures==0

func departure()->void:
    if host:
        if not await wait_for("AI takeover",func():return n.page=="play" and n.members.size()==1 and n.owners.size()==1):return
        check(n.court.pilots.size()==1 and n.owners.get(g.active)==n.me,"only host remains")
        for athlete in n.court.athletes:
            check(athlete.human==(athlete.uid==g.active),"vacated seat under AI control")
        print("WAN TAKEOVER pilots=",n.court.pilots.size())
    tap(KEY_ESCAPE)
    n.choose("leave")
    n.choose("confirm_leave")
    check(n.page=="browse" and n.court==null,"leave match")
    n.choose("offline")
    check(g.phase=="menu" and not g.networked,"solo restored")

func run()->void:
    var args:=OS.get_cmdline_user_args()
    host="host" in args
    quick="quick" in args
    gui=DisplayServer.get_name()!="headless"
    for arg in args:
        if arg.begins_with("exchange="):exchange=arg.trim_prefix("exchange=")
        if arg.begins_with("code="):expected_code=arg.trim_prefix("code=").strip_edges()
    await setup()
    if not exchange.is_absolute_path() and (host or expected_code==""):
        check(false,"provide absolute exchange path or guest code")
        await done()
        return
    var funds:int=g.growth.available(9)
    var matches:int=g.matches
    tap(KEY_N)
    n=g.online
    deadline=Time.get_ticks_msec()+60000
    if await connect_room():
        deadline=Time.get_ticks_msec()+210000
        if await start_round() and await first_match():
            if quick or await rematch():
                await departure()
    check(g.matches==matches and g.growth.available(9)==funds,"no solo rewards")
    print("WAN ", "PASS" if failures==0 else "FAIL"," host=",host," quick=",quick)
    await stop_pair()
