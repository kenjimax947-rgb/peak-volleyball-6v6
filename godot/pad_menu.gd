extends RefCounted
## The game's menus are drawn on a canvas. Use their current, enabled
## hitboxes so a disabled upgrade or a covered button can't be activated.
var page:=""
var focus:=""
var direction:=Vector2.ZERO
var repeat_in:=0.

func _skill(key:String)->bool:
    return key.begins_with("add_") or key.begins_with("sub_")

func context(g)->String:
    if g.replaying:return ""
    if g.gallery.fullscreen:return "locker"
    if g.market.page!="":return g.market.page
    if g.pause_panel!="":return g.pause_panel
    if g.paused_play:return "pause"
    if g.phase=="menu":return "upgrade" if g.upgrading else "lobby"
    if g.learning and g.tutorial.uses_cursor():return g.tutorial.state
    return "end" if g.phase=="end" else ""

func reset()->void:
    direction=Vector2.ZERO
    repeat_in=0.

func _default(g,boxes:Dictionary)->String:
    if page in ["banner","result","reveal","album","info","history"]:
        for code in ["pull1","continue","skip","scout_back"]:
            if boxes.has(code):return code
    if page=="card":return "card_fit"
    if page=="locker":return "kit0"
    if page=="clutch":return "clutch_b" if g.clutch.pick==1 else "clutch_a"
    if page=="end" and boxes.has("advance"):return "advance"
    if page=="roster":
        if g.roster_rotation>=0:return "formation_"+str(g.roster_rotation)
        for slot in g.Roster.ORDER:
            if boxes.has("swap_"+str(slot)):return "swap_"+str(slot)
        return "roster_side"
    var first:String={"pause":"resume","help":"dismiss","gamepad":"settings",
        "settings":"gamepad","bindings":"settings","good":"lesson_next",
        "retry":"lesson_retry","done":"lesson_match"}.get(page,"start")
    if page=="upgrade":
        for prefix in ["add_","sub_"]:
            var action:String=prefix+str(g.stat_focus)
            if boxes.has(action):return action
        for key in boxes:
            if key.begins_with("add_") or key.begins_with("sub_"):return key
    if boxes.has(first):return first
    return "" if boxes.is_empty() else boxes.keys()[0]

func draw(s,active:bool)->void:
    var now:=context(s.g)
    if now!=page:
        page=now
        focus=""
        reset()
    if not active or page=="" or s.hitboxes.is_empty():return
    if not s.hitboxes.has(focus):
        focus=_default(s.g,s.hitboxes)
    if page=="upgrade" and _skill(focus):s.g.stat_focus=int(focus.get_slice("_",1))
    s.selected=focus
    var rect:Rect2=s.hitboxes[focus]
    # A dark outer edge stays readable on both the white tab and gold CTA.
    s.draw_rect(rect.grow(4.),s.INK,false,8.,true)
    s.draw_rect(rect.grow(4.),s.CYAN,false,4.,true)

func neighbor(boxes:Dictionary,from:String,dir:Vector2)->String:
    var origin:Rect2=boxes[from]
    var best:=""
    var score:=INF
    var spare:=""
    var gap:=INF
    for key in boxes:
        var r:Rect2=boxes[key]
        var v:=r.get_center()-origin.get_center()
        var ahead:=v.dot(dir)
        if ahead<24.:continue
        var cross:=absf(v.cross(dir))
        # Stay on the current row for left/right. Up/down may cross the
        # gaps between rows of quite different widths (e.g. the score limit).
        if dir.x!=0. and cross>maxf(origin.size.y,r.size.y)*.55:
            # With no points left only refund buttons exist. The next
            # column may have no enabled button in the same row.
            if _skill(from) and _skill(key) and ahead>200. and cross<gap:
                spare=key
                gap=cross
            continue
        var distance:=ahead+cross*(.32 if dir.y!=0. else 1.)
        if distance<score:
            best=key
            score=distance
    return spare if best=="" else best

func _move(g,dir:Vector2)->void:
    if g.pause_panel=="tour":
        if dir.y!=0.:g.menu_action("tour_up" if dir.y<0. else "tour_down")
        else:g.menu_action("tour_left" if dir.x<0. else "tour_right")
        return
    var boxes:Dictionary=g.screen.hitboxes
    if page!=context(g) or boxes.is_empty():return
    if not boxes.has(focus):focus=_default(g,boxes)
    var next:=neighbor(boxes,focus,dir)
    if next=="":return
    focus=next
    if focus=="libero_rest":g.roster_row=6
    if focus in ["clutch_a","clutch_b"]:g.clutch.pick=int(focus=="clutch_b")
    if focus.begins_with("benchfocus_"):g.roster_row=g.Roster.ORDER.find(int(focus.trim_prefix("benchfocus_")))
    if focus.begins_with("swap_"):g.roster_row=g.Roster.ORDER.find(int(focus.trim_prefix("swap_")))
    if focus.begins_with("add_") or focus.begins_with("sub_"):
        g.stat_focus=int(focus.get_slice("_",1))
    g.screen.selected=focus
    g.screen.queue_redraw()

func steer(g,stick:Vector2,dt:float)->void:
    var dir:=Vector2.ZERO
    var threshold:=.48 if direction==Vector2.ZERO else .33
    if maxf(absf(stick.x),absf(stick.y))>threshold:
        dir=Vector2(signf(stick.x),0.) if absf(stick.x)>absf(stick.y) else Vector2(0.,signf(stick.y))
    if dir!=direction:
        direction=dir
        repeat_in=.39
        if dir!=Vector2.ZERO:_move(g,dir)
    elif dir!=Vector2.ZERO:
        repeat_in-=dt
        if repeat_in<=0.:
            _move(g,dir)
            repeat_in=.15

func _back(g)->void:
    if g.pause_panel=="bindings" and g.bindings.pending!="":g.bindings.cancel()
    elif g.pause_panel in ["bindings","gamepad"]:g.menu_action("settings")
    elif g.pause_panel!="":g.menu_action("dismiss")
    elif g.paused_play:g.resume()
    elif g.phase=="menu":
        if g.upgrading:g.menu_action("lobby")
        elif g.preview_action:g.menu_action("preview")
        elif g.model_view:g.menu_action("cover")
    elif g.learning and g.tutorial.state!="done":g.pause_now()
    else:g.show_menu()

func press(g,button:int)->void:
    var now:=context(g)
    if now=="tour":
        match button:
            JOY_BUTTON_A:g.menu_action("tour_pick")
            JOY_BUTTON_B:g.menu_action("dismiss")
            JOY_BUTTON_Y:g.menu_action("tour_current")
        return
    if g.gallery.fullscreen and button!=JOY_BUTTON_A:
        g.gallery.pad(g,button)
        return
    if g.market.page!="" and button!=JOY_BUTTON_A:
        if button==JOY_BUTTON_B:g.menu_action("scout_back")
        elif g.market.page=="card" and button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
            g.menu_action("card_prev" if button==JOY_BUTTON_LEFT_SHOULDER else "card_next")
        elif g.market.page=="result" and button==JOY_BUTTON_X:g.menu_action("show_cards")
        elif g.market.page=="banner" and button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
            g.market.step(g,1 if button==JOY_BUTTON_RIGHT_SHOULDER else -1)
        return
    if button==JOY_BUTTON_B:
        _back(g)
        return
    if button==JOY_BUTTON_A:
        if page==now and not g.screen.hitboxes.is_empty():
            if not g.screen.hitboxes.has(focus):focus=_default(g,g.screen.hitboxes)
            g.menu_action(focus)
        elif now in ["lobby","end"]:g.menu_action("advance" if g.can_advance() else "start")
        elif now=="pause":g.resume()
        elif now=="good":g.menu_action("lesson_next")
        elif now=="retry":g.menu_action("lesson_retry")
        elif now=="done":g.menu_action("lesson_match")
        return
    if g.pause_panel!="":return
    if g.paused_play:
        if button==JOY_BUTTON_START:g.resume()
        return
    if g.learning:
        if button==JOY_BUTTON_START:_back(g)
        elif button==JOY_BUTTON_BACK and now!="done":g.tutorial.retry(g)
        elif button==JOY_BUTTON_Y and now!="done":g.tutorial.advance(g)
        return
    if g.phase=="end":
        if button==JOY_BUTTON_BACK:g.start_replay()
        elif button==JOY_BUTTON_START:g.menu_action("advance" if g.can_advance() else "start")
        elif button==JOY_BUTTON_Y:g.menu_action("upgrade")
        elif g.mode=="match" and button==JOY_BUTTON_X:g.menu_action("best_replay")
        elif g.mode=="match" and button==JOY_BUTTON_RIGHT_SHOULDER:g.menu_action("report"+str((g.report.tab+1)%3))
        return
    match button:
        JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER:
            var step:=-1 if button==JOY_BUTTON_LEFT_SHOULDER else 1
            var index:int=posmod(g.LINEUP_ORDER.find(g.jersey)+step,g.LINEUP_ORDER.size())
            g.menu_action("shirt"+str(g.LINEUP_ORDER[index]))
            if focus.begins_with("shirt"):focus="shirt"+str(g.jersey)
        JOY_BUTTON_X:g.menu_action("preview")
        JOY_BUTTON_Y:g.menu_action("lobby" if g.upgrading else "upgrade")
        JOY_BUTTON_BACK:g.menu_action("help")
        JOY_BUTTON_START:g.menu_action("start")
