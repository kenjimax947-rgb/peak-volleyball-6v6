extends "res://qa/fixture.gd"
const Link=preload("res://net/link.gd")
const Code=preload("res://net/protocol.gd")
const Frame=preload("res://net/frame.gd")
var n
var peers:=[]
var accepted:={}
var rejected:=""
var frames:={}
var passwords:={}
var gui:=false

func add_guest(passcode:String)->void:
    var link=Link.new()
    peers.append(link)
    passwords[link]=passcode
    check(link.join_host("127.0.0.1",n.port)==OK,"guest starts")

func pump(count:int)->void:
    for f in count:
        await process_frame
        for link in peers:
            for ev in link.poll():
                if ev.type=="connect":
                    link.send(1,Code.encode({"k":"hello","name":"好友"+str(link.own_id),"pin":passwords[link],"v":Code.PROTOCOL}))
                elif ev.type=="packet":
                    if ev.data[0]==Frame.SIGN:
                        if not Frame.unpack(ev.data,n.round_id,-1).is_empty():frames[link.own_id]=true
                        continue
                    var d:=Code.decode(ev.data)
                    if d.get("k")=="room":
                        var roster:=Code.roster(d,link.own_id)
                        if not roster.is_empty():accepted[link.own_id]=roster.size()
                    elif d.get("k")=="reject":rejected=d.why

func mark(tag:String)->void:
    if not gui:return
    for i in 4:await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    var dest:=ProjectSettings.globalize_path("res://../../").simplify_path().trim_suffix("/")
    if dest.get_file()!=".volley-tools":dest=ProjectSettings.globalize_path("user://")
    var filename:=dest.path_join("net27ui-%d-%s.png"%[img.get_width(),tag])
    check(img.save_png(filename)==OK,"write "+filename)
    print("FRAME ",tag)

func press(code:String)->void:
    if gui:await ui(code)
    else:n.choose(code)

func type_digits(value:String)->void:
    await process_frame
    for ch in value:
        var ev:=InputEventKey.new()
        ev.keycode=ch.unicode_at(0)
        ev.physical_keycode=ev.keycode
        ev.unicode=ev.keycode
        ev.pressed=true
        Input.parse_input_event(ev)
        Input.flush_buffered_events()
        ev=ev.duplicate()
        ev.pressed=false
        Input.parse_input_event(ev)
        Input.flush_buffered_events()
    print("FIELD ",n.focus," text ",n.controls.field.text," focused ",n.controls.field.has_focus()," EDITING ",n.controls.field.is_editing())
    tap(KEY_ENTER)
    await process_frame

func run()->void:
    gui=DisplayServer.get_name()!="headless"
    await setup()
    var funds:int=g.growth.available(9)
    var home:int=g.jersey
    if gui:await ui("online")
    else:tap(KEY_N)
    n=g.online
    if n==null:
        check(false,"open via N")
        await done()
        return
    n.port=37461 if not gui else 37462
    check(n.page=="browse","browse")
    n.nickname="农林主攻"
    await mark("browse")
    await press("pin")
    await type_digits("3680")
    check(n.pin=="3680","four digits in LineEdit "+n.pin)
    await press("host")
    if n.page!="room":
        check(false,"host "+n.message)
        await done()
        return
    check(n.members.size()==1 and n.can_start(),"host only can play 11 AI")
    await mark("host")
    add_guest("9913")
    await pump(25)
    check(rejected.contains("口令") and n.members.size()==1,"wrong pin refused "+rejected)
    peers.pop_back().close()
    rejected=""
    for i in 11:add_guest("3680")
    await pump(35)
    print("ROOM admitted ",n.members.size()," peers with roster ",accepted)
    check(n.members.size()==12 and accepted.size()==11,"12 seats, 11 recipients")
    if n.members.size()!=12:
        n.disconnect_all()
        await done()
        return
    for link in peers:check(accepted.get(link.own_id,0)==12,"full list received")
    check(not n.can_start(),"wait for ready")
    add_guest("3680")
    await pump(32)
    check(rejected.contains("满") and n.members.size()==12,"13th rejected "+rejected)
    print("CAPACITY ",rejected)
    peers.pop_back().close()
    var first=peers[0]
    var original:int=n.members[first.own_id].slot
    first.send(1,Code.encode({"k":"slot","slot":3,"rev":n.revision}))
    first.send(1,Code.encode({"k":"level","levels":[99999,0],"rev":n.revision}))
    first.send(1,Code.encode({"k":"ready","on":true,"rev":n.revision}))
    await pump(8)
    check(n.members[first.own_id].slot==original and n.levels==[0,0],"no stealing or client levels")
    check(n.members[first.own_id].ready,"ready before edit")
    var obsolete:int=n.revision
    await press("level_0")
    await type_digits("37")
    await press("level_1")
    await type_digits("99999")
    await pump(4)
    check(n.levels==[37,99999],"edit both via keyboard "+str(n.levels))
    first.send(1,Code.encode({"k":"ready","on":true,"rev":obsolete}))
    await pump(6)
    check(not n.members[first.own_id].ready,"obsolete ready")
    await press("equal")
    check(n.levels==[37,37],"equal level")
    await press("max")
    check(n.levels==[99999,99999],"max")
    await press("base")
    check(n.levels==[0,0],"base")
    await press("goal_11")
    check(n.goal==11,"11")
    await press("goal_25")
    check(n.goal==25,"25")
    await press("goal_5")
    n.apply_level(0,37)
    n.apply_level(1,99999)
    for link in peers:link.send(1,Code.encode({"k":"ready","on":true,"rev":n.revision}))
    await pump(12)
    await mark("full")
    check(n.can_start(),"all ready")
    await press("start")
    await pump(16)
    check(n.page=="play" and n.owners.size()==12 and frames.size()==11,"12 human slots playing; frames "+str(frames))
    if n.page!="play":
        n.disconnect_all()
        await done()
        return
    for a in g.athletes:
        check(a.human and a.jump_level==n.levels[a.team] and a.jump_level==n.court.athletes[a.uid].jump_level,"levels on court")
    print("MATCH levels ",n.levels," frames received ",frames.size()," human ",n.owners.size())
    await mark("countdown")
    for i in 10:peers.pop_back().close()
    await pump(32)
    check(n.owners.size()==2 and n.members.size()==2 and n.court.pilots.size()==2,"fallback after ten disconnect")
    var ai:=0
    for a in n.court.athletes:
        if not a.human:ai+=1
    check(ai==10,"AI now fills ten vacated slots")
    print("TAKEOVER human ",n.owners.size()," AI ",ai)
    tap(KEY_ESCAPE)
    await pump(4)
    check(n.menu,"in-game menu")
    await mark("menu")
    await press("view")
    check(g.third_person,"third-person")
    await press("resume")
    await pump(117)
    await mark("court")
    tap(KEY_ESCAPE)
    await press("leave")
    await press("confirm_leave")
    check(n.page=="browse" and n.court==null,"host release")
    for link in peers:link.close()
    await press("host")
    await press("start")
    await pump(4)
    check(n.owners.size()==1 and n.page=="play","1 + 11")
    if n.page=="play":
        n.court.countdown=0.
        n.court.score=[4,0]
        n.court.phase="live"
        n.court.point(0,"扣球得分")
        for i in 180:
            await process_frame
            if n.page=="end":break
        check(n.page=="end" and n.score==[5,0],"end")
        await mark("end")
    n.browse("")
    await press("offline")
    check(not g.online_active and g.phase=="menu" and g.jersey==home and g.growth.available(9)==funds and g.matches==0,"solo preserved")
    await mark("solo")
    await done()
