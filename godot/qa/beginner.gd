extends "res://qa/play.gd"
func run()->void:
    await setup()
    var success:=0
    var reached:=0
    var trials:=0
    for n in [9,3,7,12,18,11,5]:
        g.menu_action("mode1")
        g.menu_action("shirt"+str(n))
        tap(KEY_ENTER)
        for i in 8:
            if g.phase!="ready":
                for k in 310:
                    await physics_frame
                    if g.phase=="ready":break
            if g.phase!="ready":break
            await physics_frame
            var target:Vector3=g.approach_target()
            check(target.is_finite(),"approach visible before calling")
            for runup in 290:
                var d:=Air.horizontal(target-g.human.position)
                if d.length()<1.42:break
                walk(d)
                await physics_frame
            button(true)
            var old:int=g.airborne_hits
            for tick in 990:
                await physics_frame
                if g.phase=="dead":break
                var left:=Air.horizontal(target-g.human.position)
                walk(left if left.length()>.36 and g.human.prep<0. and not g.human.airborne else Vector3.ZERO)
            button(false)
            for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT]:key(k,false)
            trials+=1
            reached+=int(g.airborne_hits>old)
            success+=int(g.success_this_point)
            if not g.success_this_point:print("miss #",n," ",i+1," ",g.outcome," ",g.last_floor," goal ",g.cpu.stance," hits ",g.airborne_hits)
            if g.phase!="dead":break
        print("Approach + hold left: ",n," ",g.successes," / ",g.attempts," hits ",g.airborne_hits)
        g.show_menu()
        if "short" in OS.get_cmdline_user_args():break
    check(reached==trials and trials>=8,"approach then hold left connects")
    check(success>=trials*.92,"approachable default angle")
    print("Assisted ",trials," contacts ",reached," winners ",success)
    done()
