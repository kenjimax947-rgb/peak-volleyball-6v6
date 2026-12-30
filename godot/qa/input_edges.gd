extends "res://qa/pad_play.gd"
## Exercise real single-player buttons and the network event adapter offline.
const Remote=preload("res://net/input.gd")
class Peer:
    var g
    var mirror:={"rally":1}
    var countdown:=.0
    var page:="play"
    var menu:=false
    var focus:=""
    var aim_revision:=0
    var actions:Array=[]
    func action(a:String,_arg:int=0)->void:actions.append(a)

func serve_key(k:Key)->void:
    await stage(7,0)
    if k==KEY_NONE:button(true)
    else:key(k,true)
    check(g.serving() and g.holding,"began toss "+str(k))
    for i in 19:await physics_frame
    # Inputs other than the owner must not lock an active charge.
    if k!=KEY_NONE:click()
    if k!=KEY_SPACE:tap(KEY_SPACE)
    if k!=KEY_J:tap(KEY_J)
    check(g.holding,"ignore unrelated key-up "+str(k))
    for i in 7:await physics_frame
    var level:float=g.charge
    if k==KEY_NONE:button(false)
    else:key(k,false)
    for i in 14:await physics_frame
    print("source ",k," power ",level," after ",g.charge)
    check(not g.holding and is_equal_approx(level,g.charge) and level>.025 and level<.93,"release locks partial power "+str(k))

func remote_axis(r,n,id:JoyAxis,value:float)->void:
    var ev:=InputEventJoypadMotion.new()
    ev.device=DEVICE
    ev.axis=id
    ev.axis_value=value
    r.handle(n,ev)

func remote_key(r,n,k:Key,down:bool)->void:
    var ev:=InputEventKey.new()
    ev.keycode=k
    ev.pressed=down
    ev.physical_keycode=k
    r.handle(n,ev)

func run()->void:
    await setup()
    for k in [KEY_E,KEY_SPACE,KEY_J,KEY_NONE]:await serve_key(k)
    g.bindings.codes.power=KEY_Z
    await serve_key(KEY_Z)
    await stage(7,0)
    key(KEY_Z,true)
    tap(KEY_ESCAPE)
    key(KEY_Z,false)
    check(g.charge_source=="" and not g.holding,"pause clears toss")
    await stage(7,0)
    var r=Remote.new()
    var n:=Peer.new()
    n.g=g
    n.countdown=1.
    remote_key(r,n,KEY_J,true)
    check(n.actions.is_empty() and r.serve_source=="","ignore serve before countdown")
    n.countdown=.0
    remote_key(r,n,KEY_Z,true)
    remote_key(r,n,KEY_Z,false)
    remote_key(r,n,KEY_J,false)
    check(n.actions==["power","release"] and r.serve_source=="","first legal toss owns release")
    n.actions.clear()
    for v in [.0,.32,.39,.43,.62,.86,.36,.305,.44]:remote_axis(r,n,JOY_AXIS_TRIGGER_RIGHT,v)
    check(n.actions==["power"],"squeeze triggers once despite jitter")
    remote_key(r,n,KEY_SPACE,false)
    check(n.actions==["power"],"other key cannot release RT")
    for v in [.25,.05,.42,.12]:remote_axis(r,n,JOY_AXIS_TRIGGER_RIGHT,v)
    check(n.actions==["power","release","power","release"],"release and squeeze again")
    n.actions.clear()
    remote_key(r,n,KEY_Z,true)
    remote_key(r,n,KEY_J,false)
    remote_key(r,n,KEY_Z,false)
    check(n.actions==["power","release"],"network remapped serve owner")
    for i in 3:
        g.pad.sensitivity=i
        g.pad.deadzone=i
        remote_axis(r,n,JOY_AXIS_LEFT_X,.25)
        remote_axis(r,n,JOY_AXIS_RIGHT_X,.66)
        var x:float=r.movement(n).x
        check(absf(x-g.pad._stick(Vector2(.25,0.)).x)<.0001,"online deadzone matches "+str(i))
        var expected:Vector2=g.pad.turn_delta(g,Vector2(.66,0.),.016)
        var yaw:float=g.shot_yaw
        r.tick(n,.016)
        check(absf(yaw-g.shot_yaw-expected.x)<.0001,"same fine aim "+str(i))
    await stage(9,1)
    axis(JOY_AXIS_LEFT_X,.7)
    axis(JOY_AXIS_TRIGGER_LEFT,.85)
    for i in 6:await physics_frame
    motion(25.,.0)
    g.assist.choose(2)
    for i in 8:await physics_frame
    check(not g.pad.active and not g.human.sprinting and g.manual_dir==Vector3.ZERO,"keyboard takeover cancels analog movement")
    tap(KEY_ESCAPE)
    g.menu_action("back")
    var pref:int=g.preferences.values.camera
    var lens:bool=g.third_person
    g.enable_online()
    g.preferences.toggle_lens(g)
    check(g.online_active and g.third_person!=lens and g.preferences.values.camera==pref,"online camera is session-only")
    g.online.choose("offline")
    check(not g.online_active and g.preferences.values.camera==pref and g.third_person==lens,"offline preserves camera choice")
    await finish_fixture()
