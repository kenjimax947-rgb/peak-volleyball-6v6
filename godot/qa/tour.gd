extends "res://qa/pad_play.gd"
## Test real menu controls and referee end events in the scene. A separate
## full input-driven match lives in qa/play.gd.
var rendered:=false
var safe_disk:=false

func choose(code:String)->void:
    if rendered:await ui(code)
    else:g.menu_action(code)

func photo(id:String)->void:
    if rendered:await grab("tour/"+id)

func decide(home:bool)->void:
    g.score=[4,0] if home else [0,4]
    g.phase="live"
    g.point(0 if home else 1,"扣球得分")
    for frame in 380:
        if g.phase=="end":break
        await physics_frame
    check(g.phase=="end","referee ended game")

func run()->void:
    rendered=DisplayServer.get_name()!="headless"
    if rendered:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"tour"))
    await setup()
    var t=g.tour
    var path:=OS.get_user_data_dir().replace("\\","/").to_lower()
    safe_disk="/.volley-tools/qa-profile-tour-" in path and not FileAccess.file_exists(g.PROFILE)
    root.size=Vector2i(1440,810)
    for i in 24:await process_frame
    check(t.SCHOOLS.size()==119 and t.cleared==0 and t.stage==0,"new campaign")
    check(t.school(0)=="浙江农林大学" and t.opponent(0)=="农林野球队" and t.venue(0)=="东湖校区体育馆","first campus")
    var names:={}
    var teams:={}
    var cities:={}
    var count:int=g.hall.get_child_count()
    for i in t.SCHOOLS.size():
        names[t.school(i)]=true
        teams[t.opponent(i)]=true
        cities[t.city(i)]=true
        if i>0:check(t.rank_at(i)>t.rank_at(i-1),"increasing rank "+str(i))
        g._set_campus(i)
        check(g.hall._opponent_labels[0].text==t.opponent(i) and g.hall._school_labels[0].text==t.school(i),"arena signs "+str(i))
        check(g.hall.get_child_count()==count,"no node leak")
    check(names.size()==119 and teams.size()==119 and cities.size()==11,"unique schools and teams")
    g._set_campus(0)
    await photo("lobby")
    if rendered:
        for code in g.screen.hitboxes:check(not code.begins_with("level"),"difficulty picker removed")
    await choose("tour")
    await process_frame
    await process_frame
    await photo("route")
    check(g.pause_panel=="tour" and not g.human.visible,"schedule camera")
    await choose("tour_row_1")
    tap(KEY_ENTER)
    check(t.stage==0 and t.cursor==1 and g.pause_panel=="tour" and not t.select(1),"locked stage cannot start")
    if rendered:check(not g.screen.hitboxes.has("tour_pick"),"no locked button")
    await photo("locked")
    await choose("tour_right")
    check(t.cursor==9,"next page")
    tap(KEY_END)
    check(t.cursor==118 and t.school(118)=="浙江大学","last school")
    await photo("last")
    root.size=Vector2i(800,450)
    tap(KEY_HOME)
    for i in 6:tap(KEY_RIGHT)
    await choose("tour_row_55")
    check(t.cursor==55,"long name")
    await photo("small")
    tap(KEY_ESCAPE)
    await process_frame
    await process_frame
    check(g.hall._opponent_labels[0].text=="农林野球队" and g.pause_panel=="" and g.human.visible,"cancel preview")
    await photo("small-lobby")
    tap(KEY_L)
    hit(JOY_BUTTON_DPAD_DOWN)
    hit(JOY_BUTTON_A)
    check(g.pause_panel=="tour" and t.cursor==1 and t.stage==0,"pad preview locked")
    hit(JOY_BUTTON_DPAD_RIGHT)
    check(t.cursor==9,"pad page")
    hit(JOY_BUTTON_Y)
    check(t.cursor==0,"pad frontier")
    hit(JOY_BUTTON_A)
    check(g.pause_panel=="" and t.stage==0,"pad choose")
    tap(KEY_L)
    await choose("tour_pick")
    check(t.stage==0 and g.pause_panel=="","confirm and return")
    root.size=Vector2i(1280,720)
    await choose("start")
    await photo("court")
    check(g.mode=="match" and g.cpu.tour_rank==0.,"first game")
    await decide(false)
    check(t.cleared==0 and not g.can_advance(),"loss locks next game")
    await photo("loss")
    tap(KEY_ENTER)
    check(g.phase=="ready" and t.stage==0,"retry")
    await decide(true)
    check(t.cleared==1 and t.stage==0 and g.can_advance(),"first win")
    g.emit_event("end")
    g._consume()
    check(t.cleared==1 and g.matches==2 and g.wins==1,"idempotent")
    await photo("win")
    if safe_disk:
        g.test_run=false
        g._save()
        g.test_run=true
        var restored:=Game.new()
        restored._restore()
        check(not t.unsaved and restored.tour.cleared==1 and restored.tour.stage==1 and restored.wins==1,"saved to disk")
        restored.free()
        print("Verified isolated progress reload")
    await choose("advance")
    check(t.stage==1 and g.phase=="ready" and g.cpu.tour_rank>0. and g.hall._opponent_labels[0].text==t.opponent(1),"next round")
    tap(KEY_ESCAPE)
    await choose("back")
    check(t.cleared==1 and t.stage==1,"abandon")
    await choose("tour")
    await choose("tour_row_0")
    await choose("tour_pick")
    await choose("start")
    await decide(true)
    check(t.cleared==1 and not t.first_win,"rematch grants no extra stage")
    tap(KEY_ENTER)
    check(t.stage==1 and g.phase=="ready","keyboard next round")
    await decide(true)
    await choose("back")
    check(t.cleared==2 and t.stage==2,"return to newest school")
    await choose("mode1")
    await choose("start")
    check(g.cpu.tour_rank<0. and g.difficulty==1,"practice isolated")
    g.emit_event("end")
    g._consume()
    check(t.cleared==2,"practice cannot advance")
    g.show_menu()
    var cfg:=ConfigFile.new()
    cfg.set_value("zhejiang","cleared","bogus")
    t.restore(cfg)
    check(t.stage==0 and t.cleared==0,"invalid save rejected")
    for i in 118:
        check(t.select(i) and not t.select(i+1),"sequential unlocking")
        t.finish(true)
    check(t.select(118),"last unlocked")
    g.menu_action("mode0")
    g.show_menu()
    g.play()
    check(g.cpu.tour_rank==2.,"final match")
    await decide(true)
    check(t.cleared==119 and not g.can_advance(),"champion")
    await photo("complete")
    tap(KEY_ESCAPE)
    check(t.stage==118 and g.phase=="menu","final lobby")
    t.save_into(cfg)
    t.restore(cfg)
    check(t.cleared==119 and t.stage==118,"finished save")
    await photo("final-lobby")
    await choose("tour")
    root.size=Vector2i(1024,768)
    await photo("four")
    done()

