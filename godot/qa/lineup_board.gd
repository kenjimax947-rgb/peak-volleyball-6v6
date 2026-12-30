extends "res://qa/pad_ui.gd"
## Production overlay, real viewport transforms, mouse, keyboard and virtual pad.
const DEST="duel33/bench/"
const Board=preload("res://ui/lineup_board.gd")
const Roster=preload("res://roster.gd")

func picture(label:String,w:int=1280,h:int=720)->void:
    root.size=Vector2i(w,h)
    await settle()
    _boxes()
    await grab(DEST+label)

func _boxes()->void:
    var boxes:Dictionary=g.screen.hitboxes
    for action in ["dismiss","roster_side"]:check(boxes.has(action),action)
    for slot in 6:
        check(boxes.has("benchfocus_"+str(slot)),"select "+str(slot))
        check(boxes.has("swap_"+str(slot))==(not g.roster_away),"swap "+str(slot))
    for n in Roster.HOME:
        check(boxes.has("shirt"+str(n))==(not g.roster_away and not g.paused_play),"shirt "+str(n))
    check(boxes.has("libero_rest")==bool(g.paused_play and not g.roster_away),"libero button")
    for action in boxes:
        var rect:Rect2=boxes[action]
        check(Rect2(0,0,1600,900).encloses(rect),"out of frame "+action)
        check(g.screen.hit(rect.get_center()*g.screen.unit+g.screen.origin)==action,"hit "+action)
        for other in boxes:
            if action<other:check(not rect.intersects(boxes[other]),"overlap "+action+" / "+other)

func run()->void:
    if DisplayServer.get_name()=="headless":
        g.free()
        quit(2)
        return
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+DEST))
    await setup()
    for i in 12:await process_frame
    tap(KEY_R)
    await picture("menu")
    await picture("full",1600,900)
    await ui("benchfocus_2")
    check(g.roster_row==1 and g.roster.starters[2]==2,"inspect without making a change")
    await picture("small",800,450)
    tap(KEY_ENTER)
    check(g.roster.starters[2]==16,"keyboard activates the selected pair")
    tap(KEY_ENTER)
    hit(JOY_BUTTON_DPAD_DOWN)
    await settle()
    await select("benchfocus_4")
    check(g.roster_row==3,"pad inspects opposite")
    await select("swap_4")
    check(g.roster.starters[4]==18,"pad substitutes opposite")
    await select("roster_side")
    check(g.roster_away,"pad switches teams")
    await select("benchfocus_1")
    check(g.roster_row==2,"pad can inspect away")
    await picture("opponent",1024,768)
    await select("roster_side")
    await ui("shirt17")
    check(g.jersey==17 and g.roster.starters[3]==3,"selected reserve is previewed without changing the sheet")
    tap(KEY_R)
    await picture("reserve",1280,720)
    await ui("shirt6")
    tap(KEY_R)
    await picture("reserve-under-libero",1280,720)
    await ui("shirt18")
    check(g.jersey==18 and g.pause_panel=="","select libero")
    tap(KEY_ENTER)
    g.hold_auto_feed=true
    g.rotations[0]=2
    g.serving_side=0
    g.lineup()
    for p in g.athletes:g.stamina.spend(p.member_id,27.+fmod(p.uid*13.,63.))
    tap(KEY_ESCAPE)
    tap(KEY_R)
    await ui("benchfocus_2")
    check(g.jersey==3 and g.human.zone==1,"serving middle shown")
    await picture("serve",1360,600)
    await ui("dismiss")
    await ui("resume")
    g.serving_side=1
    g.lineup()
    tap(KEY_ESCAPE)
    tap(KEY_R)
    await ui("benchfocus_2")
    check(g.jersey==18 and g.human.zone==1,"receive libero shown")
    await picture("receive")
    await picture("receive-small",800,450)
    hit(JOY_BUTTON_DPAD_DOWN)
    await settle()
    await select("libero_rest")
    check(g.libero_rest and g.jersey==3,"reserve middle shown on libero rest")
    await picture("rest",1280,720)
    await select("libero_rest")
    check(g.jersey==18,"libero returns")
    await select("dismiss")
    await select("resume")
    g.toss()
    await physics_frame
    tap(KEY_ESCAPE)
    tap(KEY_R)
    await ui("swap_5")
    await ui("swap_2")
    check(g.roster.starters[2]==16 and g.field_starters[2]==2,"pending change under libero")
    check(g.roster.starters[5]==19 and g.field_starters[5]==5,"pending change on court")
    await picture("queue")
    await ui("swap_2")
    check(g.roster.starters[2]==g.field_starters[2],"cancel hidden change")
    await ui("libero_rest")
    check(g.libero_rest and g.on_court(12),"rest waits until the next point")
    await picture("pending-rest",800,450)
    await ui("libero_rest")
    await ui("roster_side")
    await picture("away-small",800,450)
    await ui("roster_side")
    await ui("dismiss")
    await ui("resume")
    for turn in 6:
        for side in 2:
            g.rotations=[turn,(turn+3)%6]
            g.serving_side=side
            g.lineup()
            tap(KEY_ESCAPE)
            tap(KEY_R)
            await settle()
            _boxes()
            for slot in 6:
                var rect:Rect2=g.screen.hitboxes["benchfocus_"+str(slot)]
                var rendered:int=Board.ROWS[(3 if rect.position.y>390 else 0)+floori((rect.position.x-75)/250)]
                check(rendered==g.athletes[slot].zone,"zone order")
            tap(KEY_TAB)
            await settle()
            _boxes()
            for slot in 6:
                var rect:Rect2=g.screen.hitboxes["benchfocus_"+str(slot)]
                var rendered:int=Board.ROWS[(3 if rect.position.y>390 else 0)+floori((rect.position.x-75)/250)]
                check(rendered==g.athletes[slot+6].zone,"away zone order")
            tap(KEY_ESCAPE)
            tap(KEY_ESCAPE)
    await finish_fixture()
