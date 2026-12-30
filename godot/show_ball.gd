extends "res://ball_art.gd"
## Visual only. Sample both halves of the flight from the same contact
## transform, so pausing or seeking never depends on the previous frame.
const Air=preload("res://air.gd")
const Athlete=preload("res://athlete.gd")
const MOVES={0:"serve",1:"set",2:"block",3:"spike",4:"tip",5:"block",12:"dive"}
const INCOMING={
    "serve":Vector3.ZERO, "set":Vector3(1.36,-4.22,1.36),
    "dive":Vector3(-1.53,-4.84,9.35), "block":Vector3(-1.16,-1.76,13.62)
}
const OUTGOING={
    "serve":Vector3(-.74,3.65,-16.), "set":Vector3(4.8,5.35,-.55),
    "dive":Vector3(.5,5.16,-3.38), "block":Vector3(-.73,-3.49,-5.8),
    "tip":Vector3(1.08,.35,-5.69), "cut":Vector3(7.53,-3.85,-15.22),
    "power":Vector3(-1.77,-5.41,-23.46), "round":Vector3(1.88,-4.65,-19.1),
    "spike":Vector3(-1.83,-4.21,-17.6)
}
const TOSS_TIME:=.60
var _points:=PackedVector3Array()
var move:=""

func _init()->void:
    name="GalleryBall"
    visible=false
    _points.resize(12)

func _anchor(model,clip:String)->Vector3:
    var bones:Array=model.contact_frame(clip)
    var curl:float=model.animation[clip][26][1]
    for k in 2:Athlete.sample_arm(_points,bones,curl,Transform3D.IDENTITY,k)
    var size:Vector3=model.scale
    # Offsets are in metres, including a 105 mm ball and the finger pads.
    # Jersey-dependent body proportions scale the hand but never the ball.
    match clip:
        "set":return (_points[2]+_points[8])*.5*size+Vector3(0,.05,-.068)
        "dive":return _points[7]*size+Vector3(0,.128,-.019)
        "tip":return _points[8]*size+Vector3(0,.022,-.12)
        _:return _points[7]*size+Vector3(0,-.012,-.133)

func _toss(model,t:float,contact:Vector3)->Vector3:
    # The left palm carries the serve up until pose 8. Solve a parabola
    # between that particular hand and the opposite hand at pose 26.
    var carry:=Vector3(0,.128,-.018)
    if t<=-TOSS_TIME:
        Athlete.sample_arm(_points,model.joints,model.grip,Transform3D.IDENTITY,0)
        return _points[1]*model.scale+carry
    var frame:Array=model.animation.serve[8]
    Athlete.sample_arm(_points,frame[0],frame[1],Transform3D.IDENTITY,0)
    var origin:Vector3=_points[1]*model.scale+carry
    var u:=1.+t/TOSS_TIME
    return origin.lerp(contact,u)+Air.FLOOR*.5*t*(t+TOSS_TIME)

func sample_at(p,clip:String,t:float,lift:float,camera:Camera3D)->void:
    move=clip
    var center:=_anchor(p.model,clip)+Vector3.UP*lift
    var point:Vector3
    if t<.0 and clip=="serve":
        point=_toss(p.model,t,center)
    else:
        var velocity:Vector3=OUTGOING[clip] if t>.0 else INCOMING.get(clip,Vector3(2.82,-1.68,.46))
        point=center+velocity*t+Air.FLOOR*(.5*t*t)
    global_position=p.to_global(point)
    var spin:=Vector3(-2.1,1.7,.6) if t<=0. else Vector3(-23.,5.,.8)
    if t>.0 and clip in ["tip","set","dive","block"]:spin=Vector3(-3.13,2.11,-1.65)
    if t>.0 and clip=="cut":spin=Vector3(-12.,22.,1.83)
    var when:=maxf(-TOSS_TIME,t) if clip=="serve" else t
    global_basis=p.global_basis*Basis(spin.normalized(),spin.length()*when)*Basis(Vector3.UP,.48)
    visible=point.y>RADIUS and camera.to_local(global_position).z<-.35
