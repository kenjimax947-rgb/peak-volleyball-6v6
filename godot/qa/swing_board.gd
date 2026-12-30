extends SceneTree
## Contact sheets in the actual arena with the game skin. Inspect the
## authored animation separately from the full Jolt/input test.
const Athlete=preload("res://athlete.gd")
const Stage=preload("res://arena.gd")
const Surface=preload("res://surfaces.gd")
var crew:=[]
var cam:=Camera3D.new()
func _initialize()->void:call_deferred("run")
func grab(file:String)->void:
    for i in 4:await RenderingServer.frame_post_draw
    var img:=root.get_texture().get_image()
    print(file," ",img.get_size()," ",img.save_png(ProjectSettings.globalize_path("res://../../.volley-tools/"+file+".png")))
func row(clip:String,ticks:Array,angle:float)->void:
    for i in crew.size():
        var p=crew[i]
        p.rotation.y=angle
        var f:float=ticks[i]
        p.model.position.y=.763*maxf(.0,1.-f*f/144.)
        p.model.sample(clip,f/30.)
        p.model.sync_mesh(.78,1.)
func run()->void:
    root.add_child(Stage.new())
    root.add_child(Surface.new())
    root.add_child(cam)
    for i in 5:
        var p=Athlete.new()
        root.add_child(p)
        p.setup(3,true)
        p.reset_at(Vector3((2.-i)*1.63,.002,6.2))
        crew.append(p)
    cam.position=Vector3(.0,1.53,1.8)
    cam.look_at(Vector3(.0,1.53,6.2))
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL
    cam.size=3.28
    row("spike",[-19,-16,-13,-10,-7],1.1)
    await grab("motion-load")
    for name in ["spike","power","round","cut","tip"]:
        row(name,[-5,-2,0,2,5],.73)
        await grab("motion-"+name)
    row("spike",[-6,-3,0,4,14],1.6)
    await grab("motion-side")
    row("power",[-6,-3,0,4,14],-.13)
    await grab("motion-front")
    quit()
