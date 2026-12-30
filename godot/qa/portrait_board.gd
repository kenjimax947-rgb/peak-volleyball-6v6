extends SceneTree
## Same meshes, skin shader and motor as the match. A fixed camera keeps
## player sizes comparable and the frame clear of the ball and HUD.
const Athlete=preload("res://athlete.gd")
const Court=preload("res://arena.gd")
const Surface=preload("res://surfaces.gd")
const View=preload("res://view.gd")
var group:=[]
var view=View.new()
var cam:Camera3D
var label:=""
var dest:=""
func _initialize()->void:call_deferred("run")
func grab(file:String)->void:
    for i in 4:await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    var output:=dest+"/"+label+file+".png"
    var result:=img.save_png(output)
    print(output," ",img.get_size()," ",result)
    if result!=OK:quit(1)
func line(spacing:float,relaxed:float,angle:float)->void:
    for i in group.size():
        var p=group[i]
        p.model.position.y=0.
        p.reset_at(Vector3((1.5-i)*spacing,.002,5.75))
        p.rotation.y=angle
        p.relaxed=relaxed
        p.body_clock=.691+.306*i
        p._pose(.0)
func point(height:float,spread:float)->void:
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL
    cam.position=Vector3(.0,height,2.8)
    cam.look_at(Vector3(.0,height,5.75))
    cam.size=spread
    cam.far=5.8
    var ratio:=float(root.size.x)/root.size.y
    view.backdrop.position=Vector3(0,0,-5.2)
    view.backdrop.scale=Vector3(ratio,1,1)*spread*1.04
    view.backdrop_material.set_shader_parameter("center",.5)
func run()->void:
    var args:=OS.get_cmdline_user_args()
    if args.size():label=args[0]
    dest=ProjectSettings.globalize_path("res://../frames")
    DirAccess.make_dir_recursive_absolute(dest)
    root.add_child(Court.new())
    root.add_child(Surface.new())
    root.add_child(view)
    cam=view.camera
    for n in [0,1,2,3]:
        var p=Athlete.new()
        root.add_child(p)
        p.setup(n,true)
        group.append(p)
    line(.32,1.,.0)
    point(1.604,maxf(.565,1.39/root.size.aspect()))
    for i in group.size():
        var p=group[i]
        p.rotation.y=[.22,.12,-.035,-.175][i]
        p.position.z+=.145*absf(1.5-i)+.028*i
        p.position.x-=p.model.joints[2].origin.x
        p.position.y+=1.625-p.model.joints[2].origin.y*p.model.scale.y
        p.model.sync_mesh(.63)
    await grab("face")
    line(.308,1.,.835)
    await grab("turn")
    line(.31,1.,-.21)
    for p in group:p.model.uniform.set_shader_parameter("blink",1.)
    await grab("blink")
    line(.32,0.,-.07)
    point(1.457,.565)
    for p in group:
        p.model.uniform.set_shader_parameter("expression",Vector3(.0,1.,.97))
        p.model.uniform.set_shader_parameter("look_mm",Vector2(-1.87,1.48))
    await grab("effort")
    line(.775,1.,.185)
    point(.928,2.007)
    await grab("line")
    line(.775,1.,PI+.185)
    await grab("back")
    line(.86,0.,-.36)
    await grab("ready")
    line(1.36,0.,-.42)
    for i in range(4):
        var p=group[i]
        p.rotation.y=[-.38,.54,-.03,.85][i]
        p.model.sample(["dig","set","block","power"][i],[0.,.0,-.023,-.137][i])
        p.model.position.y=[0.,.0,.52,.642][i]
        p.model.sync_mesh(.73,.88)
    point(1.382,3.02)
    await grab("play")
    for clip in ["serve","power","dive"]:
        var ticks:Array=[-8,-4,0,5] if clip!="dive" else [-4,0,5,10]
        line(1.54,0.,.89)
        for i in range(4):
            var p=group[i]
            p.outfit({"serve":0,"dive":2,"power":3}[clip])
            p.model.sample(clip,ticks[i]/30.)
            p.model.position.y=(.526 if clip=="serve" else .763)*maxf(0.,1.-pow(ticks[i]/12.,2.)) if clip!="dive" else .0
            p.model.sync_mesh(.76,1.)
        point(1.475,3.32)
        await grab(clip)
    quit()
