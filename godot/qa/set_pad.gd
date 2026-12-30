extends "res://qa/pad_ui.gd"
## --headless --fixed-fps 60 --script qa/set_pad.gd
## On a rendered run add -- images to exercise real menu navigation too.
func run()->void:
    await setup()
    var images:bool="images" in OS.get_cmdline_user_args()
    if images:
        hit(JOY_BUTTON_RIGHT_SHOULDER)
        hit(JOY_BUTTON_RIGHT_SHOULDER)
        await settle()
        await select("mode2")
        await select("mode3")
        await select("assist0")
        await select("set_defense")
        check(g.set_defense,"D-pad reached practice wall toggle")
        await grab("setter18-pad-lobby")
        hit(JOY_BUTTON_START)
        await settle()
    else:
        g.menu_action("assist0")
        await stage(12,3)
    var b=g.tactics
    check(g.jersey==12 and g.mode=="set" and g.phase=="ready","setter drill ready")
    check(b.selected==1,"initial flat play")
    hit(JOY_BUTTON_DPAD_LEFT)
    check(g.pad.active and b.selected==0,"left selects automatic play")
    hit(JOY_BUTTON_DPAD_LEFT)
    check(b.selected==5,"D-pad wraps backward")
    hit(JOY_BUTTON_DPAD_RIGHT)
    check(b.selected==0,"D-pad wraps forward")
    press(JOY_BUTTON_DPAD_RIGHT,true)
    for i in 31:await process_frame
    press(JOY_BUTTON_DPAD_RIGHT,false)
    check(b.selected==1,"one change per press")
    hit(JOY_BUTTON_START)
    hit(JOY_BUTTON_DPAD_RIGHT)
    check(g.paused_play and b.selected==1,"paused navigation owns D-pad")
    hit(JOY_BUTTON_START)
    check(not g.paused_play,"Start resumes")
    if images:await grab("setter18-pad-ready")
    hit(JOY_BUTTON_B)
    for i in 12:await physics_frame
    check(b.incoming(g) and b.hud(g).queued,"B feeds and queues the set")
    hit(JOY_BUTTON_DPAD_RIGHT)
    check(b.selected==2 and b.route==2,"live switch to a quick")
    if images:await grab("setter18-pad-switch")
    for f in 360:
        await physics_frame
        if b.flying(g):break
    check(b.flying(g) and b.used==2 and touched("set"),"actual set with B")
    hit(JOY_BUTTON_DPAD_LEFT)
    check(b.selected==2 and b.used==2,"released ball cannot be steered")
    for f in 600:
        await physics_frame
        if g.phase=="dead":break
    check(g.phase=="dead" and b.completed,"teammate finished attack")
    if images:await grab("setter18-pad-result")
    await stage(12,0)
    hit(JOY_BUTTON_DPAD_RIGHT)
    check(b.selected==1,"setter can preselect in a match")
    hit(JOY_BUTTON_DPAD_UP)
    check(g.assist.normal and b.selected==1,"up still cycles control style")
    await stage(9,0)
    hit(JOY_BUTTON_DPAD_LEFT)
    check(b.selected==0,"other players keep normal match controls")
    done()
