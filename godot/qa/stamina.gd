extends "res://qa/fixture.gd"
## --headless --fixed-fps 120 --script res://qa/stamina.gd
const Roster=preload("res://roster.gd")
const Touch=preload("res://touch.gd")

func levels()->Array:
    var values:=[]
    for id in Roster.PLAYERS.size():values.append(g.stamina.value(id))
    return values

func full(context:String)->void:
    var values:=levels()
    check(values.size()==26 and values.min()==100. and values.max()==100.,context)

func strike(p)->float:
    return Touch.shot(Vector3.FORWARD,-.17,"power",Vector3.DOWN,Vector3.ZERO,{},.9,0.,1.,p.power_factor())[0].length()

func next_serve()->void:
    g.toss()
    for i in 140:
        await physics_frame
        if g.phase!="toss":break
    check(g.phase=="live","actual serve contacted")

func exert(run_right:bool,block:bool)->float:
    g.begin(9)
    await next_serve()
    var before:float=g.stamina.value(3)
    var pos:Vector3=g.human.position
    if run_right:key(KEY_D,true)
    if block:check(g.jump(true),"player can block")
    for tick in 45:await physics_frame
    if run_right:
        key(KEY_D,false)
        check(g.human.position.x>pos.x+1.,"input moved player")
    if block:check(g.human.airborne,"jump actually launched")
    return before-g.stamina.value(3)

func run()->void:
    await setup()
    for pair in [[9,"马哥"],[12,"陆极霸"],[3,"胡米零"],[11,"奥"]]:
        check(Roster.player_name(Roster.home_id(pair[0]))==pair[1],"name %d"%pair[0])
    var idle:float=await exert(false,false)
    var moving:float=await exert(true,false)
    var jumping:float=await exert(false,true)
    print("Cost at rest, running, blocking: ",[idle,moving,jumping])
    check(moving>maxf(idle,0.) and jumping>maxf(idle,0.),"activity costs more than idle")
    g.begin(9)
    full("new match")
    var p=g.human
    var pace:float=p.run_pace()
    var shot:=strike(p)
    check(p.jump(),"fresh jump")
    var height:float=p.jump_power
    g.lineup()
    g.stamina.spend(3,85.)
    var tired_speed:float=p.run_pace()
    var tired_shot:=strike(p)
    check(p.jump(),"fatigued jump")
    print("Fresh and tired pace / ball speed / jump: ",[pace,shot,height]," ",[tired_speed,tired_shot,p.jump_power])
    check(tired_speed<pace and tired_shot<shot and p.jump_power<height,"fatigue affects all three actions")
    g.stamina.spend(3,200.)
    check(g.stamina.value(3)==0.,"zero floor")
    for id in 26:g.stamina.spend(id,id+1.)
    var energies:=levels()
    for r in 6:
        g.rotations=[r,5-r]
        g.lineup()
        check(levels()==energies,"rotation preserves all identities")
        var ids:=[]
        for actor in g.athletes:ids.append(actor.member_id)
        for id in 26:check(g.on_court(id)==ids.has(id),"actual lineup incl. libero %d/%d"%[r,id])
    check(g.growth.adjust(9,0,1) and g.growth.adjust(17,1,1),"separate test upgrades")
    g.show_menu()
    g.menu_action("shirt9")
    g.menu_action("start")
    full("restart")
    g.stamina.spend(3,76.)
    g.stamina.spend(17,25.)
    g.stamina.spend(20,40.)
    energies=levels()
    g.pause_now()
    g.menu_action("roster")
    g.menu_action("swap_3")
    check(g.jersey==17 and g.human.number()==17 and g.on_court(17) and not g.on_court(3),"instant controlled change")
    check(is_equal_approx(g.human.drive_scale,1.) and is_equal_approx(g.human.run_scale,1.005),"reserve's own training")
    for tick in 40:await physics_frame
    check(levels()==energies,"pause and change cannot refill anyone")
    g.menu_action("dismiss")
    g.resume()
    g.toss()
    for i in 12:await physics_frame
    g.pause_now()
    g.menu_action("roster")
    g.menu_action("swap_3")
    check(g.jersey==17 and g.human.number()==17 and not g.on_court(3),"toss queues return")
    g.menu_action("dismiss")
    g.resume()
    for i in 170:
        await physics_frame
        if g.phase=="live" and g.phase_time>.46:break
    check(g.phase=="live" and g.jersey==17,"sub remains on court through rally")
    check(g.stamina.value(3)>24. and g.stamina.value(3)<100. and g.stamina.value(17)<75.,"bench recovers gradually while reserve plays")
    check(g.stamina.value(20)>60. and g.stamina.value(20)<=100.,"away bench also recovers")
    g.point(0,"扣球得分")
    for i in 260:
        await physics_frame
        if g.phase=="ready":break
    check(g.phase=="ready" and g.jersey==9 and g.human.number()==9 and g.on_court(3),"next ball restores starter")
    check(is_equal_approx(g.human.drive_scale,1.005) and is_equal_approx(g.human.run_scale,1.),"starter training restored")
    check(g.stamina.value(3)>24. and g.stamina.value(3)<100.,"starter keeps recovered amount")
    energies=levels()
    g.start_replay()
    for i in 20:await physics_frame
    check(g.replaying and g.human.number()==17,"replay uses old player")
    g.end_replay()
    check(levels()==energies and g.human.number()==9,"replay freezes stamina and restores live identity")
    g.begin(9,"spike")
    full("practice resets fatigue")
    g.command("call")
    for i in 66:await physics_frame
    full("drills do not drain")
    await libero_rotations()
    g.begin(9)
    g.toss()
    g.pause_now()
    g.menu_action("roster")
    g.menu_action("swap_3")
    g.menu_action("dismiss")
    g.resume()
    for i in 130:
        await physics_frame
        if g.phase!="toss":break
    check(g.phase=="live" and g.jersey==9,"pause on the toss tick keeps the flight and defers the swap")
    await finish_fixture()

func libero_rotations()->void:
    g.begin(18)
    g.stamina.spend(12,54.)
    for r in 6:
        g.rotations[0]=r
        g.lineup()
        g.pause_now()
        g.menu_action("roster")
        var e:=levels()
        var first_server:int=g.athletes[g.server].number()
        for rest in [true,false]:
            g.menu_action("libero_rest")
            var on_floor:bool=not rest and r not in [2,5]
            var middle:=3 if r in [2,3,4] else 5
            check(g.libero_rest==rest and g.on_court(12)==on_floor,"libero status "+str(r))
            check(g.jersey==(18 if on_floor else middle) and g.human.number()==g.jersey,"control on libero change")
            check(g.athletes[g.server].number()==first_server and g.athletes[g.server].serve_hold,"server retained")
            var ids:={}
            var zones:={}
            for a in g.athletes.slice(0,6):
                ids[a.member_id]=true
                zones[a.zone]=true
                check((a.uid==g.server)==a.serve_hold,"one ball carrier")
            check(ids.size()==6 and zones.size()==6 and levels()==e,"unique uniforms, no stamina changes")
        g.menu_action("dismiss")
        g.resume()
    # On the sixth rotation the middle now serves instead of the controlled libero.
    g.pause_now()
    g.menu_action("roster")
    g.menu_action("libero_rest")
    g.menu_action("dismiss")
    g.resume()
    check(g.serving() and is_equal_approx(g.shot_yaw,atan2(g.human.position.x,15.)),"former libero slot takes the serve")
    for i in 180:await physics_frame
    var stopped:float=g.stamina.value(12)
    for i in 122:await physics_frame
    check(g.stamina.value(12)==stopped and stopped<49.,"holding the serve cannot refill the bench")
    await next_serve()
    check(g.stamina.value(12)>stopped,"benched libero recovers during play")
    print("All libero rotations checked, serving as ",g.jersey)
