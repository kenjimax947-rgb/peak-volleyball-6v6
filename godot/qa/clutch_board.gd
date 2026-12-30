extends "res://qa/pad_ui.gd"
## Synthetic finishes cover both branches as well as keyboard, pad and UI
## ownership. See clutch_live.gd for the unscripted point evaluation.
const DEST="duel33/"
func photo(label:String,w:int=1280,h:int=720)->void:
    if DisplayServer.get_name()=="headless":return
    root.size=Vector2i(w,h)
    await settle()
    await grab(DEST+label)

func finish_game(won:bool)->void:
    var target:int=0 if won else 1
    for k in 6:
        if g.phase!="ready":break
        g.toss()
        g.point(target,"扣球得分")
        for tick in 310:
            await physics_frame
            if g.phase in ["end","ready"]:break
    check(g.phase=="end" and g.clutch.settled,"end scored")
    check((g.score[0]>g.score[1])==won,"correct winner")

func run()->void:
    await setup()
    var tour:int=g.tour.stage
    var start:int=g.scout.tickets
    var budget:int=g.growth.available(9)
    var real_ui:bool=DisplayServer.get_name()!="headless"
    g.clutch._rng.seed=60334
    await photo("lobby")
    tap(KEY_V)
    check(g.pause_panel=="clutch" and g.clutch.options.size()==2,"choice opened")
    tap(KEY_LEFT)
    check(g.clutch.pick==0,"left selects the first option")
    tap(KEY_RIGHT)
    tap(KEY_RIGHT)
    check(g.clutch.pick==1,"right selects the second option")
    await photo("choose",1440,810)
    await photo("choose-small",800,450)
    if real_ui:
        for name_id in ["clutch_a","clutch_b"]:
            g.screen.update_cursor(g.screen.hitboxes[name_id].get_center()*g.screen.unit+g.screen.origin)
            check(g.clutch.pick==int(name_id=="clutch_b"),"confirm follows hovered card")
    tap(KEY_ESCAPE)
    check(g.pause_panel=="" and g.phase=="menu","cancel")
    if real_ui:
        hit(JOY_BUTTON_LEFT_SHOULDER)
        hit(JOY_BUTTON_RIGHT_SHOULDER)
        await settle()
        await select("clutch")
        await select("clutch_b")
    else:
        tap(KEY_V)
        tap(KEY_2)
    check(g.phase=="ready" and g.clutch.playing and g.clutch.pick==1,"start hard option")
    check(g.jersey==9,"original captain")
    var opening:Dictionary=g.clutch.current.duplicate()
    check(g.score==[opening.home,opening.away] and g.goal==opening.goal and g.rotations[0]==opening.rot and g.cpu.tactic==opening.style,"actual starting score, rotation and tactics")
    check(g.tour.stage==tour and g.court_stage()==opening.stage,"tour independent")
    await photo("opening")
    tap(KEY_ESCAPE)
    tap(KEY_R)
    tap(KEY_TAB)
    await photo("away-clutch")
    check(g.roster.starters==g.field_starters,"visiting bench does not change opponent")
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    await finish_game(false)
    check(g.clutch.wins==0 and g.scout.tickets==start and g.growth.available(9)==budget,"loss and retry do not issue rewards")
    await photo("loss")
    tap(KEY_ENTER)
    check(g.phase=="ready" and g.score==[opening.home,opening.away] and g.court_stage()==opening.stage,"retry same scenario")
    for i in 3:
        if i>0:
            tap(KEY_ENTER)
            check(g.pause_panel=="clutch","advance to route")
            if i==1:
                await photo("semis",1024,768)
                var next_pair:Array=g.clutch.options.duplicate(true)
                tap(KEY_ESCAPE)
                await photo("continuation",1280,720)
                tap(KEY_V)
                check(g.clutch.options==next_pair and g.clutch.wins==1,"pending draw survives the lobby")
                if real_ui:await ui("clutch_b")
                else:tap(KEY_2)
            else:
                await photo("finals")
                tap(KEY_2)
        check(g.phase=="ready" and g.clutch.current.leg==i,"stage "+str(i))
        check(g.clutch.playing and g.goal==[11,15,25][i],"correct goal")
        await finish_game(true)
        check(g.clutch.wins==i+1 and g.clutch.stars==2*(i+1),"advance once")
        check(g.clutch.finish(true)==0 and g.clutch.wins==i+1,"idempotent payout")
        check(g.scout.tickets==start+2*(i+1) and g.growth.available(9)==budget+i+1,"actual single payout")
        check(not g.can_advance() and g.tour.stage==tour and g.tour.cleared==0 and g.matches==0,"tour protected")
    await photo("trophy")
    check(g.clutch.best==6 and g.clutch.titles==1,"saved best candidate")
    var file:=ConfigFile.new()
    g.clutch.save_into(file)
    var other=preload("res://clutch.gd").new()
    other.restore(file)
    check(other.best==6 and other.titles==1 and not other.playing and other.wins==0,"best round trip")
    tap(KEY_ESCAPE)
    check(g.phase=="menu" and not g.clutch.playing and g.court_stage()==tour,"back to tour")
    tap(KEY_V)
    check(g.clutch.wins==0 and g.clutch.path.is_empty() and g.clutch.best==6,"new run")
    tap(KEY_ESCAPE)
    tap(KEY_ENTER)
    check(g.goal==g.match_length and g.score==[0,0] and g.athletes[g.server].number()==7,"standard game unaffected")
    await finish_fixture()
