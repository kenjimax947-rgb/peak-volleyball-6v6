extends SceneTree
const Athlete=preload("res://athlete.gd")
const Stage=preload("res://arena.gd")
const Ball=preload("res://ball_art.gd")
const Surface=preload("res://surfaces.gd")
const OUT="res://../../.volley-tools/"
var crew:=[]
var cam: Camera3D
func _initialize()->void:call_deferred("run")
func grab(file:String)->void:
    for i in 4:await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    print("image ",file," ",img.get_size()," ",img.save_png(ProjectSettings.globalize_path(OUT+file+".png")))
func run()->void:
    root.add_child(Stage.new())
    root.add_child(Surface.new())
    cam=Camera3D.new()
    root.add_child(cam)
    var ball=Ball.new()
    root.add_child(ball)
    ball.position=Vector3(0,1.62,4.42)
    for i in [0,3,2,1,6,7,8,9,10,11]:
        var p=Athlete.new()
        root.add_child(p)
        p.setup(i,true)
        p.reset_at(Vector3((crew.size()-1.5)*.91,.002,5) if i<6 else Vector3(((i-6)%3-1)*2.85,.002,-2-(i%2)*4.9))
        crew.append(p)
    cam.position=Vector3(0,1.48,2.86)
    cam.look_at(Vector3(0,1.11,5.))
    cam.fov=53
    await grab("G-roster")
    cam.position=Vector3(.56,1.626,3.98)
    cam.look_at(Vector3(.06,1.505,5.))
    cam.fov=36
    await grab("G-head")
    cam.position=Vector3(0,1.63,7.9)
    cam.look_at(Vector3(.0,2,-.9))
    cam.fov=68
    await grab("G-court")
    quit()
