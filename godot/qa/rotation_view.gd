extends "res://qa/pad_ui.gd"
## Test the real roster, the active receiving overlay and the read-only board.
const DIR="duel33/rotation/"
func save_view(name_id:String,w:int=1280,h:int=720)->void:
    root.size=Vector2i(w,h)
    await settle()
    await grab(DIR+name_id)
    var boxes:Dictionary=g.screen.hitboxes
    for id in boxes:
        var box:Rect2=boxes[id]
        check(Rect2(0,0,1600,900).encloses(box),"box on screen "+id)
        check(g.screen.hit(box.get_center()*g.screen.unit+g.screen.origin)==id,"hit test "+id)
        for other in boxes:
            if id<other:check(not box.intersects(boxes[other]),"no overlap "+id+" "+other)

func run()->void:
    if DisplayServer.get_name()=="headless":
        g.free()
        quit(2)
        return
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+DIR))
    await setup()
    tap(KEY_R)
    await ui("receive_view")
    check(g.roster_rotation==0,"roster button")
    await save_view("first")
    tap(KEY_LEFT)
    check(g.roster_rotation==5,"previous wraps")
    tap(KEY_RIGHT)
    check(g.roster_rotation==0,"next wraps")
    tap(KEY_3)
    check(g.roster_rotation==2,"third")
    await save_view("small",800,450)
    tap(KEY_TAB)
    await save_view("visitors",1024,768)
    check(g.roster_away and not g.screen.hitboxes.has("swap_2"),"opponent is read-only")
    hit(JOY_BUTTON_DPAD_UP)
    await settle()
    await select("formation_4")
    check(g.roster_rotation==4,"pad rotation")
    hit(JOY_BUTTON_B)
    check(g.roster_rotation<0 and g.pause_panel=="roster","pad returns to roster")
    tap(KEY_TAB)
    tap(KEY_ESCAPE)
    g.choose_shirt(18)
    tap(KEY_ENTER)
    g.hold_auto_feed=true
    g.third_person=true
    g.serving_side=1
    for r in 6:
        g.rotations=[r,r]
        g.lineup()
        g.hold_auto_feed=true
        g.view.reset(g)
        for f in 12:await process_frame
        check(g.phase=="ready" and g.jersey==18,"receiving with L in back")
        await save_view("court"+str(r))
        tap(KEY_ESCAPE)
        tap(KEY_R)
        tap(KEY_T)
        check(g.paused_play and g.roster_rotation==r,"same rotation "+str(r))
        await save_view("board"+str(r))
        var prev:Vector3=g.human.position
        var sheet:Array=g.roster.starters.duplicate()
        await ui("formation_"+str((r+1)%6))
        check(g.roster_rotation==(r+1)%6 and g.rotations[0]==r and g.roster.starters==sheet and g.human.position==prev,"non-mutating preview")
        tap(KEY_ESCAPE)
        if r==2:
            await ui("swap_2")
            tap(KEY_T)
            await save_view("bench")
            tap(KEY_T)
            await ui("libero_rest")
            tap(KEY_T)
            await save_view("rested")
            tap(KEY_T)
            await ui("libero_rest")
            await ui("swap_2")
        tap(KEY_ESCAPE)
        tap(KEY_ESCAPE)
        check(not g.paused_play and g.roster_rotation<0,"resume")
    g.serving_side=0
    g.lineup()
    g.view.reset(g)
    await save_view("serve")
    g.toss()
    g.point(1,"发球出界")
    for i in 113:await physics_frame
    check(g.reception.changes(g,0).size()==1 and g.reception.changes(g,0)[0].to==12,"real incoming libero")
    await save_view("incoming")
    for i in 170:
        if g.phase=="ready":break
        await physics_frame
    check(g.jersey==18 and g.human.zone==1,"next point matches card")
    g.rotations=[1,0]
    g.serving_side=1
    g.lineup()
    g.toss()
    g.point(0,"拦网得分")
    for i in 113:await physics_frame
    check(g.reception.changes(g,0).size()==1 and g.reception.changes(g,0)[0].zone==4,"returning middle")
    await save_view("return")
    await finish_fixture()
