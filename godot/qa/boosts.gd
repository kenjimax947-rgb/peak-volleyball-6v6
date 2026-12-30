extends "res://qa/fixture.gd"
## Compare the same player's real motor and strike with and without training.
const Touch=preload("res://touch.gd")

func train(n:int)->void:
    for stat in 8:train_to(n,stat,TRAINED_RANKS[stat])

func motor()->Array:
    g.menu_action("mode1")
    g.menu_action("assist2")
    tap(KEY_ENTER)
    var p=g.human
    key(KEY_D,true)
    for tick in 39:await physics_frame
    var jog:float=p.velocity.x
    key(KEY_SHIFT,true)
    for tick in 18:await physics_frame
    var sprint:float=p.velocity.x
    key(KEY_SHIFT,false)
    key(KEY_D,false)
    for tick in 49:await physics_frame
    tap(KEY_SPACE)
    var top:=0.
    for tick in 280:
        await physics_frame
        top=maxf(top,p.position.y)
    check(p.jump_clock>0. and not p.airborne,"completed jump")
    var quality:=[]
    p.reach=Vector3(.22,0.,-.03)
    p.swing=.02
    for kind in ["dig","set","dive","spike","tip","block"]:
        quality.append(Touch.quality(p,{"kind":kind,"part":8}))
    print("Jog %.3f m/s, sprint %.3f m/s, jump %.3f m, quality "%[jog,sprint,top],quality)
    g.show_menu()
    g.menu_action("assist0")
    return [jog,sprint,top,quality]

func strike(count:int)->float:
    g.rng.seed=23071
    g.menu_action("mode1")
    tap(KEY_ENTER)
    var first:=0.
    var credit:int=g.growth.available(9)
    for i in count:
        for tick in 380:
            if g.phase=="ready":break
            await physics_frame
        for tick in 8:await physics_frame
        click()
        var last:int=g.airborne_hits
        for tick in 950:
            await physics_frame
            if g.phase=="dead":break
        if i==0 and g.airborne_hits>last:first=g.strike_log[-1].v.length()*3.6
        print("Swing ",i+1," contact ",g.airborne_hits>last," ",g.outcome," ",g.last_floor)
    print("First strike %.2f km/h, contacts %d/%d, successes %d"%[first,g.airborne_hits,count,g.successes])
    check(g.airborne_hits>=ceili(count*.75),"guided attacks still connect")
    check(g.successes>=ceili(count*.5),"guided attacks can score")
    if count==8:
        for tick in 320:
            if g.phase=="end":break
            await physics_frame
        check(g.phase=="end" and g.reward_points==1 and g.growth.available(9)==credit+1,"one point for a completed training above 160 ranks")
    g.show_menu()
    return first

func run()->void:
    await setup()
    var normal:Array=await motor()
    var speed:float=await strike(1)
    train(9)
    var full:Array=await motor()
    check(is_equal_approx(full[0],normal[0]*1.50) and is_equal_approx(full[1],normal[1]*1.50),"50% movement and sprint")
    check(absf(full[2]-normal[2]-3.20)<.025 and normal[2]<.95,"four metre attack leap")
    for i in 6:
        var before:float=normal[3][i]
        check(is_equal_approx(full[3][i],lerpf(before,1.,.8) if i<3 else before),"touch quality "+str(i))
    var hard:float=await strike(8)
    check(hard>speed,"same input, faster attack")
    var tip:Array=Touch.shot(Vector3.FORWARD,-.17,"tip",Vector3.DOWN,Vector3.ZERO,{},.9)
    var trained_tip:Array=Touch.shot(Vector3.FORWARD,-.17,"tip",Vector3.DOWN,Vector3.ZERO,{},.9,.0,1.,1.1)
    check(tip==trained_tip,"power does not alter soft tips")
    g.begin(9)
    g.rotations[0]=3
    g.lineup()
    check(g.human.jump_level==160 and is_equal_approx(g.human.block_lift,3.20),"bonuses survive rotation")
    for p in g.athletes:
        if p!=g.human:check(p.run_scale==1. and p.drive_scale==1. and p.jump_level==0 and p.ball_control==0.,"AI unchanged")
    g.human.jump(false,true)
    check(is_equal_approx(g.human.jump_power,.526),"fixed service toss")
    g.show_menu()
    train(18)
    g.begin(18)
    var libero=g.human
    check(is_equal_approx(libero.ball_control,.8),"libero upgrades")
    g.begin(5)
    check(g.human==libero and g.human.number()==18 and is_equal_approx(g.human.ball_control,.8),"automatic libero carries his own training")
    g.rotations[0]=5
    g.lineup()
    check(g.human==libero and g.human.ball_control==0. and g.human.run_scale==1. and g.athletes[3].drive_scale==1.5,"slot reuse clears old player and keeps teammate")
    for selected in g.LINEUP_ORDER:
        g.begin(selected)
        for rot in 6:
            g.rotations[0]=rot
            g.lineup()
            var raised:bool=g.athletes[3].number()==9
            var front:bool=raised and g.athletes[3].zone in [2,3,4]
            for p in g.athletes:
                var n:int=p.number()
                if p.team==0:
                    var lv:=160 if n in [9,18] else 0
                    check(p.jump_level==lv and is_equal_approx(p.dive_scale,1.5 if lv else 1.),"shirt, not slot: %s rot%s"%[n,rot])
                else:
                    var middle:bool=p.shirt_id%6 in [2,5] and p.zone in [2,3,4]
                    var response:=roundi(160*(.56+.21*g.tour.rank_at(g.tour.stage))) if front and middle else 0
                    check(p.jump_level==response and p.dive_scale==1. and p.drive_scale==1.,"only rival middle gets match-specific attack lift")
                    check(is_equal_approx(p.block_lift,3.2 if raised and p.zone in [2,3,4] else .0),"no boosts from libero, bench or duplicate shirt numbers")
    g.begin(18,"match",1,true)
    check(g.human.ball_control==0.,"autopilot stays neutral")
    done()
