extends SceneTree
## Check the exported poses and the live eye shader inputs with no renderer.
const Avatar=preload("res://avatar.gd")
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,msg:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",msg)

func run()->void:
    var actor=Avatar.new()
    var target:=Node3D.new()
    root.add_child(actor)
    root.add_child(target)
    actor.build(0,true)
    actor.focus_target=target
    for clip in ["dig","set","block","dive","serve","spike","cut","tip","power","round"]:
        var sequence:Array=Avatar.animation[clip]
        var peak:=.0
        for t in range(1,sequence.size()):
            for j in 15:
                var a:Transform3D=sequence[t-1][0][j]
                var b:Transform3D=sequence[t][0][j]
                var delta:=a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion())
                peak=maxf(peak,rad_to_deg(delta))
        print(clip," max joint step ",snappedf(peak,.01)," degrees")
        check(sequence.size()==66 and is_finite(peak) and peak<90.,clip+" pose discontinuity")
    for index in 14:
        actor.select_model(index)
        var mesh:Array=actor.player_mesh.mesh.surface_get_arrays(0)
        var regions:PackedVector2Array=mesh[Mesh.ARRAY_TEX_UV2]
        var surface:PackedVector2Array=mesh[Mesh.ARRAY_TEX_UV]
        var eyes:=0
        for i in regions.size():
            if is_equal_approx(regions[i].x,-10.):
                eyes+=1
                check(surface[i].is_finite() and is_equal_approx(regions[i].y,2.),"eye skinning")
        check(eyes>30,"missing eye geometry "+str(index))
        actor.sample("power",.0)
        var pose:Array=actor.joints.duplicate()
        for side in [-1,1]:
            target.global_position=actor.to_global(pose[2]*Vector3(3.*side,2.,-3.))
            actor.sync_mesh(1.0+side*.25,.86)
            var gaze:Vector2=actor.uniform.get_shader_parameter("look_mm")
            check(gaze.x*side>.5 and gaze.y>0. and gaze.length()<2.461,"tracking "+str(index))
            check(actor.joints==pose,"eye tracking changed contacts")
        check(actor.uniform.get_shader_parameter("guide")>.4,"guide hand")
    print("14 players, 10 movements, failures ",failures)
    quit(1 if failures else 0)
