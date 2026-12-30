extends "res://qa/fixture.gd"
## Identical first set, different real button times. Never move a player
## or ball, or force the coach to pick an attack route.
const Air=preload("res://air.gd")
const Timing=preload("res://strike_timing.gd")

func start_drill(mode:int=1)->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt9")
    g.menu_action("mode"+str(mode))
    g.menu_action("feed0")
    g.menu_action("assist1")
    g.rng.seed=714238
    tap(KEY_ENTER)
    await physics_frame

func trial(lead:float)->Dictionary:
    await start_drill()
    var p=g.human
    var origin:Vector3=p.position
    for n in 105:await physics_frame
    check(Air.horizontal(origin-p.position).length()>.45 and Air.horizontal(g.approach_target()-p.position).length()<.1,"normal follows route before call")
    check(g.phase=="ready" and g.approaches==0,"runner waits for call")
    button(true)
    check(g.phase=="live","manual set requested")
    var jumped:=false
    var swung:=false
    var cue:=""
    var result:={}
    for i in 510:
        await physics_frame
        if g.phase=="dead":break
        var eta:float=g.cpu.arrival-g.clock
        if not jumped and lead>=0. and eta<=.47+p.hang_extra:
            tap(KEY_SPACE)
            jumped=true
        if jumped and not swung and lead>0. and eta<=lead and p.airborne:
            cue=g.assist.timing_hint(g)
            button(false)
            click()
            swung=true
            check(p.action=="spike" and p.swing<0.,"swing begins on input")
            if lead>.3:
                tap(KEY_H)
                check(g.assist.style==2 and p.manual_timing,"mode switch preserves committed palm")
        if not swung and p.action!="":
            check(false,"held call cannot trigger any swing")
            break
        if g.airborne_hits>0:
            result=g.strike_log[-1]
            break
    button(false)
    print("lead %.3f  jump %d  "%[lead,g.approaches],cue," -> ",result.get("timing","miss")," pos ",result.get("at","-")," v ",result.get("v","-")," spin ",result.get("spin","-"))
    if lead<=0.:
        check(g.approaches==int(lead==0.) and result.is_empty() and not p.swung_this_jump,"no automatic jump or hit")
    elif lead<=Timing.OPEN:
        check(not result.is_empty() and result.get("timing","")==cue,"timing cue and measured hit agree")
    else:check(result.is_empty(),"very early swing misses")
    return result

func run()->void:
    await setup()
    check(g.assist.enabled and g.assist.label()=="一键击球","original one-button mode")
    await start_drill()
    key(KEY_RIGHT,true)
    for n in 12:await physics_frame
    check(g.human.velocity.x>4. and not g.human.guided_step,"manual override")
    key(KEY_RIGHT,false)
    for n in 40:await physics_frame
    check(g.human.guided_step and g.human.velocity.x<0.,"release resumes running")
    tap(KEY_H)
    check(g.assist.style==2,"fully manual after normal")
    for n in 25:await physics_frame
    var rest:Vector3=g.human.position
    for n in 24:await physics_frame
    check(g.human.position.distance_to(rest)<.005,"manual stands still")
    tap(KEY_H)
    check(g.assist.enabled,"cycle back to automatic")
    tap(KEY_E)
    check(g.assist.run_style!="" or g.assist.jump_queued,"attack queued in auto")
    tap(KEY_H)
    check(g.assist.normal and g.assist.run_style=="" and not g.assist.jump_queued and g.assist.strike=="","switch clears pending swing")
    await trial(-1.)
    await trial(.0)
    await trial(.32)
    var samples:=[]
    for lead in [.183,.14,.098]:samples.append(await trial(lead))
    if samples.all(func(r):return not r.is_empty()):
        var early:Dictionary=samples[0]
        var high:Dictionary=samples[1]
        var drop:Dictionary=samples[2]
        check([early.timing,high.timing,drop.timing]==[Timing.EARLY,Timing.HIGH,Timing.DROP],"three timing bands")
        check(early.v.distance_to(high.v)>.25 and high.v.distance_to(drop.v)>.25,"measured trajectories differ")
        check(high.at.y>drop.at.y and drop.spin.length()>early.spin.length(),"low contact and increased topspin")
    train_to(9,2,160)
    await trial(-1.)
    await trial(.0)
    await trial(.32)
    for lead in [.183,.14,.098]:
        var high_ball:Dictionary=await trial(lead)
        check(not high_ball.is_empty() and high_ball.get("at",Vector3.ZERO).y>5.6,"high jump timing "+str(lead))
    for drill in [2,3,4,5]:
        await start_drill(drill)
        if drill in [3,4]:click()
        var moved:=false
        var acted:=false
        for i in 600:
            await physics_frame
            moved=moved or g.human.guided_step
            acted=acted or g.human.airborne or g.human.action!=""
            if g.phase=="dead":break
        print("drill ",drill," guided ",moved," acted ",acted)
        check(moved and not acted,"only footwork in drill "+str(drill))
    await done()
