extends "res://qa/net_rooms.gd"
const NetRoom=preload("res://net/room_link.gd")

func picture(tag:String)->void:
    if not gui:return
    for i in 3:await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    var out:=ProjectSettings.globalize_path("res://../../qa").simplify_path()
    check(img.save_png(out.path_join("rooms-%d-%s.png"%[img.get_width(),tag]))==OK,"capture "+tag)
    print("FRAME ",img.get_width()," ",tag)

func run()->void:
    gui=DisplayServer.get_name()!="headless"
    await setup()
    if gui:await ui("online")
    else:tap(KEY_N)
    n=g.online
    if n==null:
        check(false,"missing network menu")
        await done()
        return
    await press("wan")
    check(n.internet and n.page=="browse","room code tab")
    check(NetRoom.normalize("a2cd efgh-jtkw")=="A2CD-EFGH-JTKW","normalize")
    check(NetRoom.normalize("ABC1-EFGH-JTKW")=="" and NetRoom.normalize("bad")=="","bad code")
    n.nickname="农林主攻"
    await picture("lobby")
    if gui:
        for id in ["nickname","pin","code","paste_code","host","join","lan","wan","exit","offline"]:
            if not g.screen.hitboxes.has(id):
                check(false,"missing "+id)
                continue
            var hit:Rect2=g.screen.hitboxes[id]
            check(Rect2(0,0,1600,900).encloses(hit),"on screen "+id)
            check(g.screen.hit(hit.get_center()*g.screen.unit+g.screen.origin)==id,"clickable "+id)
    await press("code")
    await type_digits("1111")
    check(n.page=="browse" and n.focus=="code","invalid code stays in lobby")
    tap(KEY_ESCAPE)
    await press("lan")
    check(not n.internet and n.page=="browse","direct tab")
    await picture("lan")
    await press("wan")
    n.code=""
    await press("host")
    check(n.opening and n.page=="connecting","start pending")
    if n.page=="connecting":
        await picture("connecting")
        await press("cancel")
    check(n.page=="browse" and n.members.is_empty() and not n.hosting,"cancel")
    if "real" in OS.get_cmdline_user_args():
        await press("host")
        var end:=Time.get_ticks_msec()+60000
        while n.page=="connecting" and Time.get_ticks_msec()<end:await process_frame
        check(n.page=="room" and n.invite.length()==14 and n.me==1,"real host "+n.message)
        if n.page=="room":
            n.apply_level(0,99999)
            n.apply_level(1,37)
            await picture("room")
            await press("leave")
    n.browse("")
    await press("offline")
    check(g.phase=="menu" and not g.online_active,"back to solo")
    await done()
