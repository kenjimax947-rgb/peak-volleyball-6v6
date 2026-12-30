extends "res://qa/quickplay.gd"
## Play an entire match via controls, then exercise both replay buffers.
func init_flags()->void:
    super.init_flags()
    difficulty=0
    report=false
    want_shots=false

func joy(button_id:int)->void:
    for pressed in [true,false]:
        var ev:=InputEventJoypadButton.new()
        ev.device=71
        ev.button_index=button_id
        ev.pressed=pressed
        g._input(ev)

func shot(label:String)->void:
    if DisplayServer.get_name()=="headless":return
    await grab("star32/"+label)

func done()->void:
    for i in 4:await process_frame
    var r=g.report
    var state:=[g.score.duplicate(),g.matches,g.wins,g.scout.tickets,g.growth.available(num),g.tour.cleared]
    var frames:Array=g.last_rally
    print("Report ",r.count," player ",r.my_touches," peak ",r.top_speed," best ",r.best_index," of ",r.scores.size())
    check(g.phase=="end" and r.scores.size()==g.score[0]+g.score[1],"one result per rally")
    check(r.best_index>0 and r.best.size()>2,"ranked clip")
    check(r.count[0].get("spike",0)>=r.my_touches.get("spike",0) and r.longest>=1,"touch stats")
    check(r.top_speed[0]>.0 or r.top_speed[1]>.0,"spike recorded")
    if DisplayServer.get_name()!="headless":
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"star32"))
        await shot("report")
        await ui("report1")
        check(r.tab==1,"floor button")
        await shot("distribution")
        root.size=Vector2i(800,450)
        await ui("report2")
        check(r.tab==2,"personal tab")
        await shot("personal")
        await ui("best_replay")
    else:
        tap(KEY_TAB)
        check(r.tab==1,"floor hotkey")
        tap(KEY_C)
    check(g.replaying and r.playing,"best action")
    tap(KEY_SPACE)
    var at:float=g.replay_time
    for i in 4:await process_frame
    check(g.replay_paused and g.replay_time==at,"pause replay")
    tap(KEY_RIGHT)
    check(g.replay_time>at,"step forward")
    tap(KEY_LEFT)
    check(g.replay_time<at+.0001,"step back")
    tap(KEY_TAB)
    check(g.replay_lens==1,"wide")
    if DisplayServer.get_name()!="headless":
        var pos:Vector2=g.screen.origin+Vector2(800.,830.)*g.screen.unit
        button(true,MOUSE_BUTTON_LEFT,pos)
        button(false,MOUSE_BUTTON_LEFT,pos)
        check(absf(g.replay_time-.5*g.replay_duration)<.02,"scrub with mouse")
        await shot("replay_wide")
        await ui("r_lens")
        await ui("r_lens")
        g.seek_replay(g.replay_stroke if is_finite(g.replay_stroke) else g.replay_duration*.82)
        root.size=Vector2i(1440,810)
        await shot("replay")
        await ui("r_end")
    else:tap(KEY_ESCAPE)
    check(not g.replaying and not r.playing and is_same(g.last_rally,frames),"restore last clip")
    tap(KEY_F6)
    check(g.replaying and not r.playing,"last action")
    joy(JOY_BUTTON_A)
    joy(JOY_BUTTON_DPAD_RIGHT)
    joy(JOY_BUTTON_X)
    check(g.replay_paused and g.replay_time>0. and g.replay_lens==1,"controller A, right, X")
    joy(JOY_BUTTON_B)
    check(not g.replaying,"controller B")
    joy(JOY_BUTTON_X)
    check(g.replaying and r.playing,"controller highlight shortcut")
    if g.replaying:
        g.seek_replay(g.replay_duration-.012)
        joy(JOY_BUTTON_A)
        for i in 8:await process_frame
    check(not g.replaying and not r.playing and is_same(g.last_rally,frames),"auto restore clip")
    check(state==[g.score,g.matches,g.wins,g.scout.tickets,g.growth.available(num),g.tour.cleared],"replay never grants rewards")
    tap(KEY_ENTER)
    for i in 4:await process_frame
    check(g.phase=="ready" and r.scores.is_empty() and r.best.is_empty(),"fresh game clears report")
    await finish_fixture()

