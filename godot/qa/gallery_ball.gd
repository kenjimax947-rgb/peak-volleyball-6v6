extends "res://qa/fixture.gd"
## Test contact at the rendered skeleton, not the nominal clip's trajectory.
## Uses the game's normal 13 shirt choices and the same clock as the slider.
const Athlete=preload("res://athlete.gd")
const T0:=1.56
var contacts:=0
var upper:=INF
var lower:=-INF
var rendered:=false

func _camera_point(pos:Vector3)->Vector2:
    var camera:Camera3D=g.view.camera
    var size:=camera.get_viewport().get_visible_rect().size
    var unit:=minf(size.x/1600.,size.y/900.)
    return (camera.unproject_position(pos)-size*.5)/unit+Vector2(800.,450.)

func sample_at(seconds:float,yaw:float=.0)->void:
    g.stage_time=seconds
    g.portrait_yaw=yaw
    g.view.update(g,.0)

func check_contact(n:int,i:int)->void:
    var p=g.human
    var b=g.view.exhibition
    var t:float=i*g.CLIP_TIME+T0
    if g.gallery.fullscreen:
        g.stage_time=i*g.CLIP_TIME+.28
        g.portrait_yaw=.0
        g.menu_action("contact")
        check(g.gallery.frozen and is_equal_approx(g.stage_time,t),"locker contact jump")
        g.view.update(g,.0)
    else:sample_at(t)
    var expected:String=g.SPIKE_CLIPS[i] if n==9 else {0:"serve",1:"set",2:"block",3:"spike",4:"tip",5:"block",12:"dive"}[p.shirt_id]
    var title:="%d %s"%[n,expected]
    check(b.move==expected and b.visible and not g.ball.visible,title+" isolated ball")
    check(not b is CollisionObject3D and p.model.preview_target==b,title+" no collider and correct gaze")
    var center:Vector3=b.global_position
    var pts:=PackedVector3Array()
    pts.resize(12)
    for k in 2:Athlete.sample_arm(pts,p.model.joints,p.model.grip,p.model.global_transform,k)
    var distance:=minf(pts[6].distance_to(center),minf(pts[7].distance_to(center),pts[8].distance_to(center)))
    check(distance>.108 and distance<.148,title+" palm/ball gap "+str(distance))
    if expected=="set":
        check(absf(pts[2].distance_to(center)-pts[8].distance_to(center))<.012,title+" two hands")
    var projected:=_camera_point(center)
    print(title," hand centre %.1f mm  "%(distance*1000.),"  ",projected)
    if rendered:
        var slot:=Rect2(365,119,789,527) if g.gallery.fullscreen else Rect2(759,119,510,527)
        check(slot.has_point(projected),title+" clear of navigation and lineup")
    contacts+=1
    var start_basis:Basis=b.global_basis
    sample_at(t-.23)
    var incoming:Vector3=b.global_position
    sample_at(t+.23)
    check(incoming.distance_to(center)>.055 and b.global_position.distance_to(center)>.14,title+" flight")
    check(not start_basis.is_equal_approx(b.global_basis),title+" spin")
    for yaw in [0.,1.25,3.14,4.7]:
        sample_at(t,yaw)
        var screen_point:=_camera_point(b.global_position)
        if rendered:check(Rect2(55,105,1490,570).has_point(screen_point),title+" visible after turn "+str(screen_point))
        check(g.view.camera.position.z>.45,title+" lens cannot intersect net")
        if yaw==0.:check(center.is_equal_approx(b.global_position),title+" deterministic seek")
    if not rendered:return
    for j in 32:
        sample_at(t-T0+j*g.CLIP_TIME/32.)
        for k in [2,5,8,11,14]:
            var joint:Transform3D=p.model.joints[k]
            var pt:=_camera_point(p.model.to_global(joint.origin))
            upper=minf(upper,pt.y)
            lower=maxf(lower,pt.y)

func run()->void:
    await setup()
    rendered=DisplayServer.get_name()!="headless"
    g.set_process(false)
    root.disable_3d=false
    g.menu_action("shirt9")
    var ball_position:Vector3=g.ball.position
    var flight:int=g.ball.flight_id
    sample_at(.01)
    var p=g.human
    var foot:Transform3D=p.model.global_transform*p.model.joints[11]
    var skull:Vector3=p.model.joints[2].origin
    sample_at(1.07)
    var now:Transform3D=p.model.global_transform*p.model.joints[11]
    check(foot.origin.distance_to(now.origin)<.001 and foot.basis.is_equal_approx(now.basis),"quiet feet")
    check(skull.distance_to(p.model.joints[2].origin)>.001,"breathing")
    g.menu_action("preview")
    for size in [Vector2i(1280,720),Vector2i(800,450),Vector2i(1024,768)]:
        if not rendered and size.x!=1280:continue
        root.size=size
        await process_frame
        for cinema in [false,true]:
            if cinema:g.menu_action("locker")
            for n in g.LINEUP_ORDER:
                g.menu_action("shirt"+str(n))
                for i in (5 if n==9 else 1):check_contact(n,i)
            if cinema:
                g.menu_action("pose_1")
                sample_at(.58)
                var head:Vector3=g.human.model.to_global(g.human.model.joints[2].origin)
                if rendered:check(absf(_camera_point(head).x-800.)<1.,"centred portrait")
                check(not g.view.exhibition.visible,"ball hidden after switching to portrait")
                g.menu_action("locker_back")
    if rendered:
        print("Bone screen bounds ",upper," .. ",lower)
        check(upper>99. and lower<684.,"all major joints fit between the header and timeline")
    check(contacts==(102 if rendered else 34),"all contact variants")
    check(g.ball.position.is_equal_approx(ball_position) and g.ball.flight_id==flight,"match ball unchanged")
    g.menu_action("preview")
    sample_at(.42)
    check(not g.view.exhibition.visible and not g.ball.visible,"hidden in portrait")
    g.menu_action("preview")
    sample_at(T0)
    g.menu_action("start")
    g.view.update(g,.0)
    check(not g.view.exhibition.visible and g.ball.visible and g.phase=="ready","clean transition to play")
    await finish_fixture()
