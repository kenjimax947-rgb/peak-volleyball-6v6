extends "res://qa/fixture.gd"
## Same first pass, uniforms, set and lift for two builds. Fixed 60 Hz
## footage at game speed, slowed only in the exported comparison clip.
const Air=preload("res://air.gd")
var ready_for_shot:=false

func rim_camera()->void:
    if not ready_for_shot:return
    var cam:Camera3D=g.view.camera
    cam.position=Vector3(-.83,3.05,6.72)
    cam.fov=48.
    cam.look_at(Vector3(-1.08,1.82,.91))

func run()->void:
    await setup()
    var old:bool="previous" in OS.get_cmdline_user_args()
    g.menu_action("mode0")
    g.play()
    g.rng.seed=714304
    for shirt in [16,1,14,17,20,6]:g.roster.select(shirt)
    g.tour.select(0)
    g.begin(17,"match",1,true)
    g.screen.visible=false
    g.roster.set_opponent(63)
    g.lineup()
    g.third_person=true
    for p in g.cpu.players(g,0):
        p.serve_hold=false
        if p.shirt_id%6 in [2,5] and p.shirt_id<12:p.set_training(0,0,20,0)
    var setter=g.zone_player(0,2)
    var start:=Vector3(-1.35,1.03,6.19)
    var dest:=Vector3(1.18,2.04*setter.model.scale.y,1.43)
    var spin:=Vector3(-2.,.0,.0)
    var v:=Air.pass_speed(start,dest,1.18,spin)
    g.phase="live"
    g.last_team=0
    g.last_touch=g.zone_player(0,6).uid
    g.touches=1
    g.last_kind="dig"
    g.last_touch_time=g.clock
    g.last_legal_z=start.z
    g.ball_before=start
    g.ball.hold(start)
    g.ball.launch(v,spin)
    g.cpu.observe(g,v,spin,"set",setter.uid)
    var b=g.tactics
    b.read_pass(g,.9)
    b._restore_routes(g)
    b._automatic=false
    b.selected=b.FLAT
    b._plan(g)
    b._formation(g)
    var screen:int=b.decoy
    var frame:=-1
    var seen:=-1
    var checked:=false
    var jumped:=false
    ready_for_shot=true
    RenderingServer.frame_pre_draw.connect(rim_camera)
    for tick in 490:
        await physics_frame
        if g.athletes[screen].airborne:jumped=true
        if not g.strike_log.is_empty() and g.strike_log.size()!=seen:
            seen=g.strike_log.size()
            print("FRAME ",Engine.get_process_frames()," ",g.last_kind," by ",g.athletes[g.last_touch].number()," at ",g.ball.position," decoy ",g.athletes[screen].position)
            if seen==2:
                checked=true
                check(jumped and b.used==b.FLAT,"same play and airborne decoy")
                if old:check(g.last_touch==screen and g.last_kind=="body","old version reproduces")
                else:check(g.last_touch==b.hitter and g.last_kind in ["spike","tip"],"release reaches intended pin")
                frame=Engine.get_process_frames()
        if frame>=0 and Engine.get_process_frames()>frame+53:break
        if g.phase=="dead" and g.phase_time>.85:break
    check(checked,"observed next touch")
    RenderingServer.frame_pre_draw.disconnect(rim_camera)
    await finish_fixture()
