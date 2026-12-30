extends "res://qa/pad_play.gd"
## Production input transfer. The simulated teams have no access to a profile.
var switches:=0
var lineups:=0

func bodies()->Array:
    var record:=[g.phase,g.clock,g.ball.flight_id,g.ball.transform,g.ball.linear_velocity,g.ball.angular_velocity,g.rotations.duplicate(),g.score.duplicate(),g.roster.starters.duplicate(),g.touches,g.last_touch,g.server]
    for p in g.athletes:
        record.append([p.member_id,p.zone,p.transform,p.velocity,p.swing,p.action,p.prep,p.airborne,p.contact_used,p.jump_power,p.serve_hold,p.blocking])
    return record

func integrity(label:String,shirt:int)->void:
    var identities:={}
    var zones:={}
    var owners:=0
    for p in g.athletes:
        if p.human:owners+=1
        if p.team==1:continue
        identities[p.member_id]=1
        zones[p.zone]=1
        if p.shirt_id==12:check(p.zone in [1,5,6] and not p.serve_hold,label+" libero in back row")
        if g.phase=="ready":check(p.serve_hold==(p.uid==g.server),label+" server identity")
    check(owners==1 and g.human.human and g.human==g.athletes[g.active],label+" one human")
    check(g.human.number()==shirt and g.jersey==shirt,label+" wanted %d got %d"%[shirt,g.jersey])
    check(identities.size()==6 and zones.size()==6,label+" unique six")
    lineups+=1

func pick_zone(zone:int)->void:
    var next=g.zone_player(0,zone)
    var shirt:int=next.number()
    var before:=bodies()
    tap(KEY_ESCAPE)
    check(g.paused_play,"pause to pick")
    var owner:int=g.active
    tap(KEY_X)
    click(MOUSE_BUTTON_MIDDLE)
    check(g.active==owner and g.paused_play and before==bodies(),"no quick switch under pause")
    tap((KEY_0+zone) as Key)
    check(not g.paused_play and g.human==next and bodies()==before,"pick preserves actors and ball "+g.phase)
    integrity("select zone "+str(zone),shirt)
    switches+=1

func rotation_cases()->void:
    var base:=switches
    # A deliberate selection of L follows the new back middle. A selection
    # of MB stays in that slot during the automatic replacement.
    for reserve in [false,true]:
        for n in ([18] if "fast" in OS.get_cmdline_user_args() else [9,18,3,5]):
            var shirt:int=g.Roster.number(g.Roster.slot(n)+14) if reserve and n!=18 else n
            for i in 6:
                if reserve:g.roster.select(g.Roster.number(i+14))
                else:g.roster.select(g.Roster.number(i))
            g.begin(shirt)
            for rot in 6:
                for zone in 6:
                    g.begin(shirt)
                    g.rotations[0]=rot
                    g.lineup()
                    var chosen:int=g.zone_player(0,zone+1).number()
                    pick_zone(zone+1)
                    g.rotations[0]=(rot+1)%6
                    g.lineup()
                    var slot:int=(zone+rot)%6
                    if chosen==18 and g.libero_control:slot=2 if (rot+1)%6 in [2,3,4] else 5
                    var next:int=(slot-rot-1+6)%6+1
                    var expected_number:int=18 if slot in [2,5] and next in [5,6] else g.Roster.number(g.roster.starters[slot])
                    integrity("%d rot %d zone %d"%[shirt,rot,zone+1],expected_number)
                    check(g.reward_jersey()==shirt,"opening shirt after rotation")
                    check(g.athletes[g.server].zone==1 and g.athletes[g.server].shirt_id!=12,"no libero serves")
    print("Rotation selections ",switches-base," validated lineups ",lineups)

func quick_key(method:int)->void:
    var to:int=g.control.target(g)
    var before:=bodies()
    var phase:String=g.phase
    check(to>=0 and to!=g.active,"available "+phase)
    if to<0:return
    var previous=g.human
    var expected:int=g.athletes[to].number()
    match method:
        0:tap(KEY_X)
        1:click(MOUSE_BUTTON_MIDDLE)
        2:
            axis(JOY_AXIS_TRIGGER_LEFT,.97)
            hit(JOY_BUTTON_DPAD_RIGHT)
            axis(JOY_AXIS_TRIGGER_LEFT,0.)
    check(g.active==to and not previous.human,phase+" switch hotkey")
    check(not g.assist.down and not g.assist.jump_queued and not g.assist.block_queued and g.assist.strike=="" and g.assist.run_style=="" and not g.pass_call and not g.holding,phase+" no inherited buffers")
    check(before==bodies(),phase+" seamless transfer")
    integrity(phase,expected)
    switches+=1

func live_cases()->void:
    await stage(9,0)
    tap(KEY_C)
    button(true)
    check(g.pass_call and g.assist.down,"first owner queued")
    quick_key(0)
    button(false)
    check(g.serving(),"serve transferred")
    button(true)
    check(g.phase=="toss" and g.holding,"charged toss")
    for i in 15:await physics_frame
    quick_key(1)
    button(false)
    for i in 150:
        if g.phase!="toss":break
        await physics_frame
    check(g.phase=="live","former server finishes serve")
    if g.control.target(g)<0:pick_zone(4)
    quick_key(2)
    var owner:int=g.active
    for i in 1500:
        if g.phase=="dead":break
        await physics_frame
    check(g.phase=="dead" and owner==g.active,"no automatic change before whistle")
    if g.control.target(g)<0:pick_zone(4)
    quick_key(0)
    var chosen:int=g.jersey
    for i in 260:
        if g.phase=="ready":break
        await physics_frame
    integrity("new serve",chosen)
    tap(KEY_ESCAPE)
    g.menu_action("start")
    integrity("restart",9)
    pick_zone(2)
    var route:int=g.tactics.selected
    quick_key(2)
    check(route==g.tactics.selected,"LT+Right leaves setter route alone")
    g.show_menu()
    tap(KEY_X)
    click(MOUSE_BUTTON_MIDDLE)
    check(g.phase=="menu" and g.jersey==9,"back to opening role")
    print("Live handoffs through serve, pass and point ",switches)

func restricted()->void:
    for i in range(1,7):
        await stage(9,i)
        var owner:int=g.active
        tap(KEY_X)
        click(MOUSE_BUTTON_MIDDLE)
        check(g.active==owner and not g.control.enabled(g),"drill "+str(i))
    g.show_menu()
    g.tutorial.start(g)
    var prev:int=g.active
    tap(KEY_X)
    click(MOUSE_BUTTON_MIDDLE)
    check(not g.control.enabled(g) and g.active==prev and g.learning,"tutorial")
    g.show_menu()
    g.begin(9,"match",1,true)
    tap(KEY_X)
    check(not g.control.enabled(g) and not g.human.human and g.active==3,"autopilot")

func next_server()->void:
    for rot in 6:
        g.begin(18)
        g.serving_side=1
        g.rotations[0]=rot
        g.lineup()
        g.toss()
        g.point(0,"test")
        var uid:int=-1
        for p in g.cpu.players(g,0):
            if p.member_id==g.roster.starters[g.rotations[0]]:uid=p.uid
        if uid==-1 or uid==g.active:continue
        var tgt:int=g.control.target(g)
        check(tgt==uid and g.control.intent(g)=="发球","r%d libero to next server expected uid%d got %d"%[rot,uid,tgt])
        if tgt==uid:
            tap(KEY_X)
            g.lineup()
            check(g.serving(),"take next server")

    # A queued substitution means next server is still on the bench.
    g.begin(9)
    g.toss()
    g.point(0,"test")
    g.pause_now()
    g.menu_action("roster")
    g.menu_action("swap_0")
    g.menu_action("dismiss")
    g.resume()
    check(g.control.target(g)==-1,"no invalid recommendation when next server is a substitute")
    tap(KEY_X)
    check(g.jersey==9,"no transfer to an absent teammate")
    g.lineup()
    check(g.athletes[g.server].member_id==g.roster.starters[0],"reserve takes over at next serve")

func starter_change()->void:
    g.show_menu()
    g.roster.select(12)
    g.menu_action("mode0")
    g.menu_action("shirt9")
    g.play()
    tap(KEY_ESCAPE)
    g.menu_action("roster")
    g.menu_action("swap_3")
    g.menu_action("dismiss")
    check(g.jersey==17 and g.reward_jersey()==9 and g.preferred_jersey()==17,"real substitution and match credit")
    tap(KEY_2)
    tap(KEY_F5)
    g.view.update(g,.016)
    check(g.jersey==12 and g.human.marker.visible,"wide view marks the temporary setter")
    tap(KEY_ESCAPE)
    g.menu_action("start")
    g.view.update(g,.016)
    check(g.jersey==17 and g.reward_jersey()==17 and g.roster.starters[3]==17,"restart keeps reserve starting")
    check(g.third_person,"selected wide camera persists through restart")
    for p in g.athletes:
        check(p.marker.visible==(p==g.human),"only the active player keeps a wide-camera marker")
    tap(KEY_ESCAPE)
    tap(KEY_6)
    g.show_menu()
    check(g.jersey==17,"switch does not erase the new starter")

func run()->void:
    await setup()
    await live_cases()
    next_server()
    rotation_cases()
    await restricted()
    starter_change()
    await finish_fixture()

