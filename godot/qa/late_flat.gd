extends "res://qa/fixture.gd"
## The middle might have jumped for a different play when the setter
## changes their mind. Try both sides of the takeoff with real setter input.
const Air=preload("res://air.gd")
var trials:=0
var collisions:=0
var connected:=0
var retained:=0
var late:=0

func feed(x:float,z:float,level:int,deadline:float,first_call:int)->void:
    g.rng.seed=714304
    for shirt in [16,1,14,17,20,6]:g.roster.select(shirt)
    g.begin(1,"match",1)
    var setter=g.human
    var middle=g.athletes[2]
    middle.set_training(0,0,level,0)
    g.athletes[g.server].serve_hold=false
    var start:=Vector3(-1.35,1.03,6.19)
    var aim:=Vector3(x,2.04*setter.model.scale.y,z)
    var spin:=Vector3(-2.,.0,.0)
    var v:=Air.pass_speed(start,aim,1.18,spin)
    g.phase="live"
    g.last_team=0
    g.last_touch=g.zone_player(0,6).uid
    g.last_kind="dig"
    g.touches=1
    g.last_touch_time=g.clock
    g.last_legal_z=start.z
    g.ball_before=start
    g.ball.hold(start)
    g.ball.launch(v,spin)
    var b=g.tactics
    g.cpu.observe(g,v,spin,"set",setter.uid)
    b.read_pass(g,.9)
    tap(KEY_0+first_call)
    click(MOUSE_BUTTON_RIGHT)
    var changed:=false
    var stuck:=false
    var released:=false
    var contact:=-1
    var who:=-1
    var play:=-1
    var reason:=""
    for f in 620:
        await physics_frame
        if not changed and b.waiting(g) and g.cpu.arrival-g.clock<=deadline:
            changed=true
            stuck=middle.airborne or middle.prep>=.0
            if stuck:
                late+=1
                if "multi" in OS.get_cmdline_user_args():
                    tap(KEY_3)
                    tap(KEY_4)
                    tap(KEY_3)
            tap(KEY_1)
            check(b.selected==1,"next choice retained")
            reason=b.note
            if deadline>.24:check(b.route==1,"early switch to flat")
        if g.last_kind=="set" and not released:
            released=true
            who=b.hitter
            play=b.used
            if play!=b.FLAT:retained+=1
        if released and g.last_touch!=setter.uid:
            contact=g.last_touch
            if g.last_kind=="body":collisions+=1
            if g.last_touch==who and g.last_kind in ["spike","tip"]:connected+=1
            break
        if g.phase=="dead":break
    trials+=1
    check(changed and released,"issued and physically set")
    if "detail" in OS.get_cmdline_user_args() or g.last_kind=="body" or contact!=who:
        print("turn ",trials," x=",x," z=",z," lv=",level," eta=",deadline," start=",first_call," planted=",stuck," play=",play," reason=",reason," hitter=",who," next=",contact," kind=",g.last_kind," at=",g.ball.position.snappedf(.01))
    check(g.last_kind!="body","a late flat cannot run into a teammate")
    check(not released or contact==who or contact==-1,"only intended attacker may play")

func run()->void:
    await setup()
    g.menu_action("mode0")
    g.menu_action("shirt1")
    tap(KEY_ENTER)
    for row in [[1.18,1.43,20],[.78,1.78,20],[1.63,1.25,10]]:
        for key in [5,2]:
            for delay in [.57,.105,.055]:
                await feed(row[0],row[1],row[2],delay,key)
    check(late>0 and retained==late and connected==trials,"move early, keep the viable play after takeoff")
    print("Late switches ",late," retained ",retained," hits ",connected,"/",trials," teammate collisions ",collisions)
    await finish_fixture()
