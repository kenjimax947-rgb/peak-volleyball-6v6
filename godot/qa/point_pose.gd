extends "res://qa/fixture.gd"
## Sample the same motor poses as a play tick. Freeze the world while checking
## the decorative layer so this test remains independent of court timing.
const Reactions=preload("res://point_pose.gd")
var layer:=Reactions.new()
var frames:=0
var highest:=0.
var fastest:=0.
var turn_rate:=0.
var nearest:=INF
var arm_error:=.0
var leg_error:=.0
var render_poses:=false
var seen:={}
var baseline:={}
var contact_samples:={}
var last:={}

func prepare()->void:
    g.set_process(false)
    g.set_physics_process(false)
    root.disable_3d=false
    g.screen.visible=false
    g.ball.freeze=true
    g.ball.visible=false
    g.third_person=true
    g.phase="dead"
    g.winner=0
    g.score=[1,0]
    g.last_floor=Vector3(1.,.0,-6.)
    g.view.update(g,.0)
    for p in g.athletes:
        p.visible=true
        p.serve_hold=false
        p.reset_at(Vector3((p.uid%6-2.5)*1.32,0.,p.side*4.))
        p.marker.visible=false
        p.model.set_eyes(false)
        p.body_clock=1.
        p.head_pitch=-.18
        contact_samples[p.uid]=p.joints_now.duplicate()

func stage(t:float)->void:
    g.phase_time=t
    for p in g.athletes:
        p.body_clock=1.+t
        p._pose(.0,render_poses)
        baseline[p.uid]=p.model.joints.duplicate()
    layer.apply(g)

func verify()->void:
    for p in g.athletes:
        var j:Array=p.model.joints
        var base:Array=baseline[p.uid]
        check(p.joints_now==contact_samples[p.uid],"unmodified contact samples")
        for k in [11,14]:
            check(j[k]==base[k],"foot stays planted")
            var ankle:Vector3=j[k-1]*Vector3(0,-.426,0)
            leg_error=maxf(leg_error,ankle.distance_to(j[k].origin))
        for k in [3,6]:
            var elbow:Vector3=j[k]*Vector3(0,-.313,0)
            var wrist:Vector3=j[k+1]*Vector3(0,-.287,0)
            arm_error=maxf(arm_error,maxf(wrist.distance_to(j[k+2].origin),elbow.distance_to(j[k+1].origin)))
            nearest=minf(nearest,j[2].origin.distance_to(wrist))
            highest=maxf(highest,wrist.y)
        if last.has(p.uid):
            for k in [2,3,4,5,6,7,8]:
                var before:Quaternion=last[p.uid][k].basis.get_rotation_quaternion()
                var now:Quaternion=j[k].basis.get_rotation_quaternion()
                turn_rate=maxf(turn_rate,before.angle_to(now))
                var d:float=last[p.uid][k].origin.distance_to(j[k].origin)
                fastest=maxf(fastest,d)
        last[p.uid]=j.duplicate()
        if j[2]!=base[2]:seen[p.uid]=true

func near_net()->void:
    var hitter=g.athletes[3]
    var original:Vector3=hitter.position
    hitter.position.z=.25
    g.score=[4,3]
    g.winner=0
    g.strike_log=[{"id":3}]
    g.touch_total=1
    var clearance:=INF
    for frame in range(58,219):
        stage(frame/120.)
        for k in [5,8]:
            var j:Transform3D=hitter.model.global_transform*hitter.model.joints[k]
            for y in [.0,-.073,-.132]:
                var pt:=j*Vector3(.0,y,.0)
                if pt.y>1.43:clearance=minf(clearance,pt.z)
    print("Minimum raised hand to net ",clearance)
    check(is_finite(clearance) and clearance>.04,"compact fist stays on the landing side")
    hitter.position=original

func photo(name:String)->void:
    for i in 3:await RenderingServer.frame_post_draw
    var where:=ProjectSettings.globalize_path("res://../../tmp/v32/reactions/frames/")
    DirAccess.make_dir_recursive_absolute(where)
    check(root.get_texture().get_image().save_png(where+name+".png")==OK,name+" render")

func portraits()->void:
    render_poses=true
    var cam:Camera3D=g.view.camera
    cam.position=Vector3(0.,1.39,1.21)
    cam.fov=34.
    cam.look_at(Vector3(.0,1.11,5.12))
    var ids:=[1,2,5]
    for p in g.athletes:
        p.visible=p.uid in ids
        if p.visible:
            p.reset_at(Vector3((ids.find(p.uid)-1)*1.24,0,5.12))
            p.head_pitch=-.2
    g.score=[1,0]
    g.winner=0
    g.strike_log=[]
    g.touch_total=0
    for t in [.49,.78,.88,1.,1.11,1.35,1.58]:
        stage(t)
        await photo("won"+str(roundi(t*100)))
    g.score=[1,1]
    g.winner=1
    stage(.91)
    await photo("lost")
    g.winner=0
    g.score=[2,1]
    g.strike_log=[{"id":2}]
    g.touch_total=1
    stage(.977)
    await photo("star")
    var hero=g.athletes[2]
    cam.position=Vector3(-.27,1.72,4.12)
    cam.look_at(Vector3(.0,1.612,5.12))
    cam.fov=28.
    stage(.86)
    var act:Vector3=hero.model.uniform.get_shader_parameter("expression")
    check(act.z>.65,"visible scoring exhale")
    await photo("cheer")
    stage(1.32)
    await photo("smile")
    # The normal motor always overwrites a score reaction before another rally.
    hero._pose(.0)
    var reset:Vector3=hero.model.uniform.get_shader_parameter("expression")
    check(reset.x==.0 and reset.z<.17,"ordinary pose restores expression")
    await photo("rest")

func lifecycle()->void:
    prepare()
    render_poses=true
    g.winner=0
    g.score=[2,2]
    g.touch_total=1
    g.strike_log=[{"id":g.active}]
    var hero=g.human
    var mat=hero.model.uniform
    g.third_person=true
    g.clock=.2
    stage(.2)
    var a:Dictionary=g._snapshot()
    g.clock=.34
    stage(.34)
    var b:Dictionary=g._snapshot()
    g.last_rally=[a,b]
    g.clock=.866
    stage(.866)
    var expression:Vector3=mat.get_shader_parameter("expression")
    check(expression.z>.65,"lead player reacts")
    g.view.update(g,.0)
    check(g.view.point_cam.showing and g.view.point_cam.hero==g.active and not hero.model.fp,"production camera selects visible scorer")
    g.pause_now()
    var paused_pose:Array=hero.model.joints.duplicate()
    layer.apply(g)
    check(g.paused_play and paused_pose==hero.model.joints and mat.get_shader_parameter("expression")==expression,"pause freezes face and body")
    g.resume()
    g.start_replay()
    g._advance_replay(.02)
    check(g.replaying and mat.get_shader_parameter("expression").x==.0,"ordinary replay has no score reaction")
    g.end_replay()
    stage(.866)
    check(not g.replaying and mat.get_shader_parameter("expression").is_equal_approx(expression),"resume re-evaluates the pose")
    g.lineup()
    check(g.phase=="ready" and mat.get_shader_parameter("expression").x==.0,"next rally restores face")
    g.show_menu()
    check(g.phase=="menu" and g.human.model.uniform.get_shader_parameter("expression").z<.64,"portrait face after returning to lobby")

func run()->void:
    await setup()
    g.menu_action("start")
    layer=g.point_pose
    prepare()
    for n in range(1,7):
        g.winner=n%2
        g.score=[n,0]
        g.strike_log=[{"id":6*g.winner+2},{"id":6*(1-g.winner)+3}]
        g.touch_total=2
        last.clear()
        for i in range(57,220):
            stage(i/120.)
            verify()
            frames+=1
        check(layer.scorer()==6*g.winner+2,"attacker before a deflection")
    check(seen.size()==12,"both teams respond")
    check(arm_error<.0001 and leg_error<.0001,"connected skeleton")
    check(nearest>.13 and highest>1.81,"safe fist clearance and overhead response")
    check(fastest<.119 and turn_rate<.29,"temporal continuity")
    print("Maximum joint angular step: ",turn_rate)
    print("Frames ",frames," across ",seen.size()," players. Wrist height ",highest," nearest head ",nearest," largest frame displacement ",fastest," gap arms ",arm_error," legs ",leg_error)
    near_net()
    g.third_person=false
    g.preferences.values.motion=2
    stage(.96)
    check(g.human.model.joints==baseline[g.active],"no first-person obstruction in stable mode")
    g.preferences.values.motion=1
    g.preferences.score_shots=false
    stage(.96)
    check(g.human.model.joints==baseline[g.active],"no first-person obstruction with cutaways off")
    g.preferences.score_shots=true
    stage(.96)
    check(g.human.model.joints!=baseline[g.active],"cutaway includes selected player")
    g.third_person=true
    var p=g.athletes[2]
    p.action="dive"
    stage(.98)
    check(p.model.joints==baseline[2],"protect dive")
    p.action=""
    p.airborne=true
    stage(1.04)
    check(p.model.joints==baseline[2],"protect airborne")
    p.airborne=false
    p.landing=.1
    stage(1.14)
    check(p.model.joints==baseline[2],"protect landing")
    p.landing=.0
    for key in ["paused_play","learning","replaying"]:
        g.set(key,true)
        stage(1.2)
        check(p.model.joints==baseline[2],"no reaction during "+key)
        g.set(key,false)
    g.mode="spike"
    stage(1.2)
    check(p.model.joints==baseline[2],"no training interference")
    g.mode="match"
    if DisplayServer.get_name()!="headless" and "images" in OS.get_cmdline_user_args():
        await portraits()
    lifecycle()
    await finish_fixture()

