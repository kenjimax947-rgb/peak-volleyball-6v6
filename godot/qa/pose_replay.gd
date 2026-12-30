extends "res://qa/fixture.gd"
## A replay must resample the pose clock without advancing the live player.
func run()->void:
    await setup()
    g.menu_action("shirt9")
    g.menu_action("start")
    var p=g.human
    var model=p.model
    model.set_eyes(false)
    p.body_clock=1.55
    p.airborne=false
    p.gait_strength=.2
    model.sample("power",-.1)
    var a:Dictionary=g._snapshot()
    p.airborne=true
    p.body_clock=1.65
    model.sample("power",.0)
    var b:Dictionary=g._snapshot()
    var live_pose:Array=model.joints.duplicate()
    model.sync_mesh(1.65,1.)
    var live:=Vector3(model.uniform.get_shader_parameter("expression"))
    g._seek(a,b,.5)
    check(is_equal_approx(model.last_pose_time,1.60),"interpolated actor clock")
    check(is_equal_approx(model.uniform.get_shader_parameter("ruffle"),.6*sin(17.*1.6+model.id)),"interpolated effort")
    check(is_equal_approx(p.body_clock,1.65) and p.airborne,"preserve simulation state")
    g._seek(b)
    check(model.joints==live_pose,"restore skeleton")
    check(model.uniform.get_shader_parameter("expression").is_equal_approx(live),"restore expression")
    done()
