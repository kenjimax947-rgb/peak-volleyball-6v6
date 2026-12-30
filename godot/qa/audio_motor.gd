extends "res://qa/fixture.gd"
## Only feed retail key events. Read shoe events immediately after the motor
## so the test distinguishes real steps from menu clicks and ball sounds.
func wait_ticks(n:int)->void:
    for i in n:await physics_frame

func run()->void:
    await setup()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("feed0")
    g.menu_action("assist2")
    if not g.sound_on:g.menu_action("sound")
    tap(KEY_ENTER)
    await wait_ticks(125)
    check(g.phase=="ready" and g.footfall_count==0,"no sound while stationary")
    var last:=-1
    var tones:={}
    var step_count:=0
    key(KEY_D,true)
    for i in 150:
        await physics_frame
        if g.footfall_count>step_count:
            step_count=g.footfall_count
            check(g.last_foley=="step","moving steps")
            var take:int=g.audio._take.get("step",-1)
            check(take>=0 and take!=last,"alternate shoe sound")
            tones[take]=true
            last=take
        if step_count>=3 and g.clock-g.last_step>.124:break
    print("Running steps ",step_count," unique takes ",tones.size()," at ",g.human.position)
    check(step_count>=3 and tones.size()>=2,"different takes")
    key(KEY_D,false)
    await wait_ticks(3)
    check(g.last_foley=="brake" and g.footfall_count==step_count+1,"one braking contact")
    await wait_ticks(45)
    var still:int=g.footfall_count
    await wait_ticks(72)
    check(g.footfall_count==still,"braking tail does not restart")
    tap(KEY_SPACE)
    var flew:=false
    for i in 180:
        await physics_frame
        if g.human.airborne:
            flew=true
            check(g.footfall_count==still,"no air steps")
        elif flew:break
    print("Jump before/after ",still," / ",g.footfall_count," cue ",g.last_foley)
    check(flew and g.footfall_count==still+1 and g.last_foley=="land","single landing")
    g.menu_action("sound")
    var cursor:int=g.audio._next
    var muted_before:int=g.footfall_count
    key(KEY_A,true)
    await wait_ticks(64)
    key(KEY_A,false)
    await wait_ticks(30)
    check(g.footfall_count>muted_before,"mute preserves motor")
    check(g.audio._next==cursor,"mute does not start new voices")
    for v in g.audio._voices:check(not v.playing,"all voices stopped")
    g.menu_action("sound")
    var previous:float=g.last_step
    g.show_menu()
    tap(KEY_F1)
    check(g.learning and g.last_step<0. and g.last_brake<0. and g.footfall_count==0,"new lesson resets step gates")
    key(KEY_D,true)
    await wait_ticks(70)
    key(KEY_D,false)
    print("Last pre-lesson step ",previous," lesson step ",g.last_step," count ",g.footfall_count)
    check(g.footfall_count>0 and g.last_step<previous,"lesson shoes start on new clock")
    g.menu_action("lesson_retry")
    check(g.last_step<0. and g.last_brake<0. and g.footfall_count==0,"retraining clears shoe cooldowns")
    done()
