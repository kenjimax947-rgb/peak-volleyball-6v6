extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script qa/sky_subs.gd [-- 9417]
## Keep the same setter, rotation slots and pass. Switch only who wears the kit.
const Roster=preload("res://roster.gd")
var feed_seed:=9417

func swap(slot:int,n:int)->void:
    g.menu_action("roster")
    check(g.pause_panel=="roster" and g.can_swap(slot),"roster open for slot %d"%slot)
    g.menu_action("swap_"+str(slot))
    g.menu_action("dismiss")
    check(g.roster.starters[slot]==Roster.home_id(n),"lineup selects #%d"%n)

func verify_kit(slot:int,n:int,lvl:int)->void:
    var p=g.athletes[slot]
    check(p.shirt_id==slot and p.number()==n and p.member_id==Roster.home_id(n),"actual member #%d in slot %d"%[n,slot])
    check(p.jump_level==lvl and g.growth.level(n,2)==lvl,"jump follows #%d, expected %d, got %d"%[n,lvl,p.jump_level])
    check(g.human.number()==12 and g.human.jump_level==0,"unchanged setter #12")

func attack(slot:int,n:int,lvl:int,tired:bool=false)->Dictionary:
    var tag:="%s #%d Lv%d"%["flat" if slot==3 else "quick",n,lvl]
    g.rng.seed=feed_seed
    tap(KEY_ENTER)
    for tick in 15:await physics_frame
    check(g.phase=="ready" and g.mode=="set",tag+" ready")
    verify_kit(slot,n,lvl)
    var p=g.athletes[slot]
    if tired:
        g.stamina.reset(true)
        g.stamina.spend(p.member_id,95.)
        tag+=" (tired)"
    var loss:float=p.jump_loss()
    tap(KEY_1 if slot==3 else KEY_2)
    await physics_frame
    var preview:Vector3=g.tactics.target
    check(preview.is_finite() and g.tactics.hitter==slot,tag+" preview runner")
    click(MOUSE_BUTTON_RIGHT)
    var release:=-1.
    var jump:=-1.
    var feet:=.0
    var apex:=.0
    var time:=.0
    var at:=Vector3.ZERO
    var hand:=Vector3.ZERO
    var crossed:=false
    for tick in 1800:
        await physics_frame
        feet=maxf(feet,p.position.y)
        if jump<0. and p.airborne:jump=g.clock
        if release<0. and g.last_touch==g.active and g.last_kind=="set":
            release=g.last_touch_time
            hand=g.strike_log.back().at
        if release>=0. and time==0.:
            apex=maxf(apex,g.ball.position.y)
            if g.last_kind=="spike" and g.last_team==0:
                time=g.last_touch_time-release
                at=g.strike_log.back().at
                check(g.last_touch==slot and p.number()==n and p.airborne and g.tactics.completed,tag+" actual runner and airborne hit")
                if slot==2:check(jump>=0. and jump<release and g.strike_log.back().incoming.y>0.,tag+" first tempo")
        if time>0. and g.ball.position.z<-.1:crossed=true
        if g.phase in ["dead","end"]:break
    print(tag," preview=",preview.snappedf(.01)," hand=",hand.snappedf(.01)," peak=",snappedf(apex,.01)," feet=",snappedf(feet,.01)," spike=",at.snappedf(.01)," flight=",snappedf(time,.001)," floor=",g.last_floor.snappedf(.01))
    check(time>.12 and crossed and g.last_floor.is_finite(),tag+" complete set, spike and landing")
    check(at.x< -2.25 if slot==3 else absf(at.x)<2.,tag+" requested lane")
    if lvl>=110:check(feet>2.8 and at.y>feet+1.7,tag+" elevated jump and real high contact")
    else:check(feet>.6 and feet<1.15 and at.y>2.5 and at.y<3.5,tag+" ordinary jump and contact")
    if g.phase!="end":tap(KEY_ESCAPE)
    g.menu_action("back")
    return {"preview":preview.y,"feet":feet,"at":at.y,"apex":apex,"time":time,"loss":loss}

func compare(slot:int,starter:int,reserve:int)->void:
    var base:=await attack(slot,starter,0)
    swap(slot,reserve)
    var high:=await attack(slot,reserve,0)
    for level in [110,160,240]:
        train_to(reserve,2,level)
        var next:=await attack(slot,reserve,level)
        for key in ["preview","feet","at","apex"]:
            check(next[key]>high[key]+.25,"#%d Lv%d increases %s"%[reserve,level,key])
        high=next
    if slot==3:
        var tired:=await attack(slot,reserve,240,true)
        check(tired.loss>.12 and high.loss==0.,"fatigue contrast")
        for key in ["preview","at","feet"]:
            var delta:float=high[key]-tired[key]
            check(absf(delta-tired.loss)<.08,"fatigue adjusts "+key+" exactly once")
    swap(slot,starter)
    var again:=await attack(slot,starter,0)
    for field in ["preview","feet","at","apex","time"]:
        check(absf(base[field]-again[field])<.16,"#%d returns to original %s"%[starter,field])
        var increase:float=high[field]-base[field]
        check(increase>(.2 if field=="time" else 1.7),"#%d boosts %s after swap"%[reserve,field])

func run()->void:
    await setup()
    var args:=OS.get_cmdline_user_args()
    if not args.is_empty():feed_seed=int(args[0])
    g.menu_action("shirt12")
    g.menu_action("mode3")
    g.menu_action("assist0")
    if g.set_defense:g.menu_action("set_defense")
    await compare(3,9,17)
    await compare(2,3,14)
    g.menu_action("mode0")
    tap(KEY_ENTER)
    await physics_frame
    tap(KEY_ESCAPE)
    check(g.paused_play and g.phase=="ready" and g.mode=="match","paused before serve")
    var server:int=g.server
    for entry in [[3,17,240],[2,14,240],[3,9,0],[2,3,0]]:
        swap(entry[0],entry[1])
        verify_kit(entry[0],entry[1],entry[2])
        check(g.server==server and g.phase=="ready" and g.paused_play,"no reset of service")
    g.menu_action("resume")
    check(not g.paused_play,"resume after substitution")
    tap(KEY_ESCAPE)
    swap(3,17)
    g.menu_action("resume")
    var spiker=g.athletes[3]
    spiker.reset_at(spiker.position)
    check(spiker.jump_loss()==0. and spiker.jump(),"fresh #17 jump")
    var fresh:float=spiker.jump_power
    spiker.reset_at(spiker.position)
    g.stamina.reset(true)
    var before:float=spiker.contact_height(3.013)
    var unaffected:float=g.athletes[2].contact_height(3.033)
    g.stamina.spend(spiker.member_id,95.)
    var loss:float=spiker.jump_loss()
    check(loss>.12 and absf(before-spiker.contact_height(3.013)-loss)<.001,"height follows tired hitter")
    check(g.athletes[2].contact_height(3.033)==unaffected,"fatigue of outside hitter cannot lower middle")
    check(spiker.jump() and is_equal_approx(spiker.jump_power,fresh-loss),"fatigue applied exactly once")
    print("Tired #17 height ",before," -> ",spiker.contact_height(3.013)," jump ",spiker.jump_power)
    done()
