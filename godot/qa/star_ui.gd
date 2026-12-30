extends "res://qa/fixture.gd"
func photo(id:String)->void:
    await grab("star31/"+id)

func run()->void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"star31"))
    await setup()
    root.size=Vector2i(1440,810)
    await photo("home")
    await ui("scout")
    await photo("banner")
    check(g.market.page=="banner","banner")
    await ui("info")
    await photo("rules")
    tap(KEY_ESCAPE)
    await ui("pull10")
    check(g.scout.total==10 and g.scout.tickets==10,"ten pulls")
    tap(KEY_U)
    check(g.market.page=="reveal","cannot start a match")
    g.market.clock=.87
    await photo("volley")
    g.market.clock=2.52
    await photo("spotlight")
    await ui("skip")
    g.market.clock=1.4
    await photo("result")
    var earned:=0
    for card in g.market.receipt:earned+=card.points
    var actual:=0
    for n in g.Roster.HOME:actual+=g.growth.available(n)-3
    check(earned==actual,"each training point credited")
    var n:int=g.market.receipt[0].shirt
    await ui("train_"+str(n)+"_0")
    check(g.upgrading and g.jersey==n,"training action")
    await photo("trained")
    tap(KEY_ESCAPE)
    root.size=Vector2i(800,450)
    await photo("small")
    tap(KEY_G)
    await photo("banner-small")
    await ui("pull1")
    g.market.clock=3.4
    await process_frame
    await process_frame
    check(g.market.page=="result","auto reveal")
    g.market.clock=1.1
    await photo("single")
    await ui("continue")
    await ui("pull10")
    check(g.scout.tickets==9 and g.market.page=="banner","short balance")
    await photo("short")
    await ui("history")
    await photo("history")
    await ui("older")
    check(g.market.sheet==1,"next ten")
    await ui("scout_back")
    await ui("album")
    await photo("album")
    await ui("tier5")
    check(g.market.tier==5,"gallery rarity")
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    await ui("shirt9")
    await photo("model")
    tap(KEY_ESCAPE)
    await ui("start")
    check(g.phase=="ready","start")
    g.score=[4,0]
    g.phase="live"
    g.point(0,"扣球得分")
    for frame in 340:
        if g.phase=="end":break
        await physics_frame
    check(g.phase=="end" and g.scout.tickets==12,"match ticket reward")
    g.emit_event("end")
    g._consume()
    check(g.scout.tickets==12,"no duplicate payout")
    await photo("won")
    await finish_fixture()

