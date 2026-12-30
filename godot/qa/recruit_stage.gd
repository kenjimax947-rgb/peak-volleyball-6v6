extends "res://qa/fixture.gd"
## Reproducible presentation. Find a ten-pull with a featured card using
## the production drop table. No alteration to the game's odds or currency.
const Scout=preload("res://scout.gd")
func pick_seed(n:int,needed:int)->int:
    for i in 1200:
        var s=Scout.new()
        s.select_feature(n)
        s._rng.seed=i
        var cards=s.draw(10)
        for j in cards.size():
            var c=cards[j]
            if c.stars==needed and c.shirt==n and c.fresh:
                print("featured ",n," seed ",i," card ",j+1," / ",cards.map(func(p):return str(p.shirt)+"·"+str(p.stars)))
                return i
    check(false,"featured seed")
    return -1

func run()->void:
    await setup()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"star32"))
    var first:=pick_seed(9,5)
    var latter:=pick_seed(18,5)
    var m=g.market
    for i in 2:
        root.size=Vector2i(1440,810) if i==0 else Vector2i(800,450)
        tap(KEY_G)
        if i==1:
            tap(KEY_LEFT)
            check(g.scout.featured==18,"libero banner")
        g.scout._rng.seed=first if i==0 else latter
        await ui("pull10")
        check(m.best==5 and m.highlight.shirt==g.scout.featured and m.receipt.size()==10,"natural five-star")
        var received=m.receipt.duplicate(true)
        while m.clock<.83 and m.page=="reveal":await process_frame
        if i==0:await grab("star32/flight")
        while m.clock<2.5 and m.page=="reveal":await process_frame
        await grab("star32/hero"+str(m.highlight.shirt))
        check(m.stage.actor.number()==m.highlight.shirt,"actual actor")
        check(m.stage.actor.model.uniform.get_shader_parameter("kit_style")==5,"actual uniform")
        while m.page=="reveal" and m.clock<4.:await process_frame
        check(m.page=="result" and m.stage.world.render_target_update_mode==SubViewport.UPDATE_DISABLED,"shuts down reveal")
        m.clock=1.5
        await grab("star32/draw"+str(m.highlight.shirt))
        await ui("show_cards")
        for k in 10:
            check(m.page=="card" and m.inspect_index==k,"shows card "+str(k))
            var current:Dictionary=received[k]
            check(m.stage.actor.number()==current.shirt and m.stage.actor.model.uniform.get_shader_parameter("kit_style")==current.stars,"uses actual shirt and tier")
            if k==2:
                m.clock=.9
                await grab("star32/detail"+str(i))
            tap(KEY_RIGHT)
        check(m.inspect_index==0,"wrap")
        await ui("show_5")
        var fifth:int=received[5].shirt
        check(m.stage.actor.number()==fifth and m.inspect_index==5,"thumbnail")
        var original:int=g.jersey
        tap(KEY_K)
        check(g.gallery.fullscreen and g.gallery.demo==received[5].stars,"viewer to locker")
        tap(KEY_ESCAPE)
        check(m.page=="card" and m.inspect_index==5 and m.stage.actor.number()==fifth,"same view restored")
        check(g.jersey==original,"try-on preserves main player")
        if i==1:
            tap(KEY_K)
            await ui("shirt18")
            tap(KEY_ESCAPE)
            check(g.jersey==original and g.preview_jersey<0,"temporary libero does not replace main player")
        tap(KEY_ESCAPE)
        check(m.page=="result" and received==m.receipt,"receipt intact")
        check(m.stage.world.render_target_update_mode==SubViewport.UPDATE_DISABLED,"paused hidden stage")
        check(g.scout.total==10*(i+1) and g.scout.tickets==10*(1-i),"no extra draw")
        for n in g.scout.BANNERS:check(g.scout.wearing(n)==0,"no forced equip")
        if i==1:
            tap(KEY_V)
            tap(KEY_LEFT)
            await ui("card_play")
            check(g.jersey==18 and not g.upgrading and g.current_mode==0,"explicitly choose libero")
        else:
            tap(KEY_ESCAPE)
            tap(KEY_ESCAPE)
        check(m.page=="" and not g.gallery.fullscreen,"return home")
    await finish_fixture()

