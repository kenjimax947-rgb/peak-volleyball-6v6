extends "res://qa/fixture.gd"
## Godot --write-movie <path>.avi --fixed-fps 30 --script res://qa/star_demo.gd
func hold(frames:int)->void:
    for frame in frames:await process_frame
func run()->void:
    await setup()
    await hold(44)
    await ui("scout")
    await hold(59)
    await ui("pull10")
    while g.market.page=="reveal":await process_frame
    await hold(76)
    await ui("continue")
    await ui("album")
    await hold(43)
    await ui("scout_back")
    await ui("scout_back")
    await ui("shirt9")
    for frame in 54:
        g.portrait_yaw=sin(frame/54.*PI)*.63
        await process_frame
    g.portrait_yaw=0.
    await ui("preview")
    await hold(96)
    await finish_fixture()
