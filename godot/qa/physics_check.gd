extends SceneTree
const Ball=preload("res://volleyball.gd")
const Air=preload("res://air.gd")
const StaticCourt=preload("res://surfaces.gd")
var contacts: Array[String] = []
var failures:=0
var ball:RigidBody3D
var first_hit:Vector3

func _initialize()->void:
    call_deferred("_run")

func _check(cond:bool,what:String)->void:
    if not cond:
        print("FAIL  ",what)
        failures+=1

func _touch(body:Node)->void:
    if contacts.size()==0:first_hit=ball.position
    contacts.append(str(body.name))

func _launch(p:Vector3,v:Vector3,w:Vector3)->Array:
    ball.hold(p)
    await physics_frame
    await physics_frame
    contacts.clear()
    first_hit=Vector3.INF
    ball.launch(v,w)
    var top:=0.
    var back:=false
    for t in 374:
        await physics_frame
        if ball.linear_velocity.z>0.01:back=true
        top=maxf(top,ball.position.y)
        if contacts.has("Floor"):break
    print("flight ",v," spin ",w," first ",first_hit," hits ",contacts," vel ",ball.linear_velocity)
    return [ball.position,top,back]

func _run()->void:
    print("Engine ",ProjectSettings.get_setting("physics/3d/physics_engine"))
    root.add_child(StaticCourt.new())
    ball=Ball.new()
    ball.setup(false)
    root.add_child(ball)
    ball.body_entered.connect(_touch)
    var p:=Vector3(0,3.05,1.)
    var v:=Vector3(.5,-2.4,-16.)
    var w:=Vector3(-26,0,0)
    var f:=Air.path(p,v,w)
    var spin=await _launch(p,v,w)
    _check(contacts==["Floor"],"open trajectory")
    _check(first_hit.distance_to(f.p)<.21,"prediction must agree with Jolt")
    ball.hold(p)
    await physics_frame
    await physics_frame
    ball.launch(Vector3(0.,-5.,-29.),Vector3.LEFT*Air.MAX_SPIN)
    await physics_frame
    _check(absf(ball.angular_velocity.length()-Air.MAX_SPIN)<.29,"strong topspin retained by Jolt")
    await _launch(p,v,Vector3(26,0,0))
    _check(first_hit.z<spin[0].z-.43,"Magnus drop")
    await _launch(p,Vector3(0,1,-16),Vector3(0,30,0))
    _check(first_hit.x<-.25,"side spin")
    var net=await _launch(Vector3(0,1.88,1.65),Vector3(0,1,-29),w)
    _check(contacts.has("Mesh") and net[2] and net[0].z>0,"high speed net rebound")
    await _launch(Vector3(1.,2.517,1.25),Vector3(0,.25,-22),w)
    _check(contacts.has("Cord") or contacts.has("Tape"),"tape collision")
    await _launch(Vector3(4.5,3.,1.4),Vector3(0,1,-26),w)
    _check(contacts.any(func(x):return x.begins_with("Antenna")),"antenna")
    await _launch(Vector3.ZERO+Vector3(0,1.7,8.0),Vector3(0,5.3,-20.4),Vector3(-9,0,0))
    _check(not Air.in_bounds(first_hit) and first_hit.z< -9.,"out")
    _check(Air.in_bounds(Vector3(4.5,.105,9)) and not Air.in_bounds(Vector3(-4.501,.105,0)),"lines")
    print("Physics failures: ",failures)
    quit(1 if failures else 0)
