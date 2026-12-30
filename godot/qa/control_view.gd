extends "res://qa/fixture.gd"
func run()->void:
    await setup()
    root.size=Vector2i(800,450)
    for i in 6:await process_frame
    await ui("assist1")
    check(g.assist.normal,"select normal in campaign")
    await grab("modes-home")
    await ui("mode1")
    await ui("assist2")
    check(not g.assist.normal and not g.assist.enabled,"manual in practice")
    await ui("assist0")
    check(g.assist.enabled,"auto in practice")
    await ui("assist1")
    await ui("defense")
    check(g.training_defense and g.assist.normal,"defense separate")
    await ui("defense")
    await grab("modes-practice")
    await ui("help")
    await grab("modes-help")
    await ui("dismiss")
    g.rng.seed=714238
    root.size=Vector2i(1280,720)
    await ui("start")
    for i in 55:await process_frame
    await grab("modes-ready")
    click()
    var took:=false
    var shot:=false
    var saw:=false
    for i in 260:
        await physics_frame
        var left:float=g.cpu.arrival-g.clock
        if not took and left<=.47:
            tap(KEY_SPACE)
            took=true
        if took and not saw and left<.164 and g.human.airborne:
            saw=true
            await grab("modes-hit")
        if not shot and left<=.137:
            click()
            shot=true
        if g.airborne_hits>0:
            for j in 8:await process_frame
            await grab("modes-result")
            break
    check(saw and shot and g.airborne_hits==1,"normal strike rendered")
    await done()
