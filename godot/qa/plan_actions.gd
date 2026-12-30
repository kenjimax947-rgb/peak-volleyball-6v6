extends "res://qa/pad_play.gd"
## Verify the gameplay keys, setter priority, physical aims, pre-serve
## overlap limits, role transfer and defensive commands on actual frames.
const Air=preload("res://air.gd")

func pre_serve()->void:
    g.begin(11)
    g.serving_side=1
    g.lineup()
    await physics_frame
    var old=g.human
    var front=g.zone_player(0,4)
    key(KEY_W,true)
    for i in 95:
        await physics_frame
        if old.position.z-front.position.z<.41:break
    check(old.velocity.z<-.5,"transferring a moving runner")
    tap(KEY_X)
    key(KEY_W,false)
    check(g.jersey==18 and not old.human,"passer takeover")
    for i in 360:
        await physics_frame
        if g.phase=="live":break
        check(old.position.z>=front.position.z+.217,"no overlap during handoff and brake")
    check(g.phase=="live","normal serve contact")
    for r in [2,5]:
        for resting in [false,true]:
            g.begin(9)
            g.rotations[0]=r
            g.libero_rest=resting
            g.lineup()
            var num:int=g.athletes[r].number()
            g.toss()
            g.point(1,"fixture")
            check(g.control.target(g)==r,"incoming back-row slot")
            tap(KEY_X)
            check(g.active==r and g.jersey==num,"do not change old bodies")
            for i in 340:
                await physics_frame
                if g.phase=="ready":break
            check(g.phase=="ready" and g.active==r and g.jersey==(num if resting else 18),"control follows receiving slot")
            check(g.human.zone==1 and not g.serving(),"receiving in 1")
    g.begin(12)
    g.serving_side=1
    g.rotations[0]=3
    g.lineup()
    var start:Vector3=g.human.position
    for i in 360:
        await physics_frame
        if g.phase=="live":break
        check(Air.horizontal(g.human.position-start).length()<.02,"S stays hidden until contact")
    if g.cpu.receiver!=g.active:
        for i in 41:await physics_frame
        check(g.human.position.z<start.z-.6,"S releases with assisted feet")
    else:check(false,"seed needed an emergency pickup")

func serve()->void:
    g.begin(7)
    await physics_frame
    check(g.serving(),"actual server")
    tap(KEY_1)
    var yaw:float=g.shot_yaw
    tap(KEY_3)
    check(g.plan.lane==3 and yaw>g.shot_yaw+.2,"different manual aim angles")
    tap(KEY_0)
    check(g.plan.lane==0,"free aim")
    hit(JOY_BUTTON_DPAD_LEFT)
    check(g.plan.lane==1,"gamepad direction")
    click(MOUSE_BUTTON_WHEEL_DOWN)
    check(g.plan.lane==2,"wheel direction")
    motion(55.,0.)
    check(g.plan.lane==0,"deliberate mouse takeover")
    tap(KEY_3)
    button(true)
    for i in 45:await physics_frame
    button(false)
    for i in 90:
        await physics_frame
        if g.phase=="live":break
    check(g.phase=="live" and g.last_kind=="serve" and g.last_touch==g.active,"actual launch")
    check(g.plan.lane==0 and g.plan.last_lane==3,"clear at hand contact")
    var ev:Dictionary=g.strike_log.back()
    var path:=Air.outgoing(ev.at,ev.v,ev.spin)
    print("Actual right service forecast ",path.p)
    check(path.p.x>1.25 and path.p.z<-.5,"serve actually travels to the right")
    for i in 340:
        await physics_frame
        if g.phase!="live" or g.cpu.duty=="set":break
    check(g.phase=="live" and g.cpu.duty=="set" and g.cpu.receiver>=6,"rival building attack")
    var pos:Vector3=g.ball.position
    var vel:Vector3=g.ball.linear_velocity
    var id:int=g.cpu.receiver
    var place:Vector3=g.cpu.stance
    var back:int=g.zone_player(0,6).uid
    var z:float=g.cpu.support[back].z
    tap(KEY_7)
    check(g.plan.shape==0 and g.cpu.support[back].z<z-.6,"shallow coverage")
    tap(KEY_9)
    check(g.plan.shape==2 and g.cpu.support[back].z>z+.6,"deep coverage")
    tap(KEY_8)
    check(is_equal_approx(g.cpu.support[back].z,z),"return to base without drift")
    check(g.ball.position==pos and g.ball.linear_velocity==vel and g.cpu.receiver==id and g.cpu.stance==place,"guard cannot rewrite flight or chosen defender")
    hit(JOY_BUTTON_DPAD_RIGHT)
    check(g.plan.shape==2,"controller shape")
    tap(KEY_ESCAPE)
    check(g.paused_play and not g.plan.can_guard(g),"block tactical keys while paused")
    tap(KEY_ESCAPE)
    g.lineup()
    check(g.plan.shape==2 and g.plan.lane==0,"defence persists, no queued attack")

func isolation()->void:
    g.begin(12)
    tap(KEY_2)
    check(g.tactics.selected==2 and g.plan.lane==0 and g.plan.shape==1,"setter priority and reset")
    click(MOUSE_BUTTON_WHEEL_DOWN)
    check(g.tactics.selected==3,"wheel changes set")
    hit(JOY_BUTTON_DPAD_LEFT)
    check(g.tactics.selected==2,"pad changes set")
    g.rotations[0]=1
    g.lineup()
    tap(KEY_1)
    check(g.serving() and g.plan.lane==1 and g.tactics.selected==2,"serving setter aims, keeps set")
    tap(KEY_X)
    check(not g.serving() and g.plan.lane==0,"clear when switching players")
    g.begin(9,"spike")
    check(not g.plan.enabled(g) and not g.plan.choose(g,3),"drills isolated")
    g.begin(9)
    g.networked=true
    check(not g.plan.enabled(g),"online controls untouched")
    g.networked=false
    g.replaying=true
    check(not g.plan.enabled(g),"replay owns input")
    g.replaying=false

func run()->void:
    await setup()
    g.rng.seed=714238
    await pre_serve()
    g.rng.seed=714238
    await serve()
    isolation()
    await finish_fixture()
