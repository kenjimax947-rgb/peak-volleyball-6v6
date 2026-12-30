extends SceneTree
## Isolate the contact margin from the posed arm. Run at the normal tick rate.
const Athlete=preload("res://athlete.gd")
const Touch=preload("res://touch.gd")
const Air=preload("res://air.gd")
var failures:=0

func _initialize()->void:
    call_deferred("run")

func check(ok:bool,why:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",why)

func brush(index:int,kind:String,miss:float,player:bool)->bool:
    var pts:=PackedVector3Array()
    pts.resize(16)
    pts.fill(Vector3.ONE*9.)
    pts[index]=Vector3.ZERO
    var p:={"uid":0,"attack":Athlete.Stroke.new(),"human":player,"manual_timing":true,"prev":pts,"joints_now":pts}
    var old:=Vector3(Air.R+Touch.RADII[index]+miss,.08,0.)
    return not Touch.probe(p,old,old-Vector3.UP*.12,1./120.,kind).is_empty()

func pose(p,offset:Vector3,player:bool)->Vector3:
    p.reset_at(Vector3.ZERO)
    p.human=player
    p.manual_timing=true
    p.airborne=true
    p.jump_clock=.38
    var target:Vector3=(Athlete.Stroke.POCKET+offset)*p.model.scale
    check(p.start_move("spike",target,"main"),"one swing")
    p.swing=.0
    p._pose(.0)
    var j:Array=p.model.joints
    check(absf(j[6].origin.distance_to(j[7].origin)-.313)<.001 and absf(j[7].origin.distance_to(j[8].origin)-.287)<.001,"constant arm lengths")
    check(p.position==Vector3.ZERO,"feet never move to meet the ball")
    return j[6].origin

func run()->void:
    for k in [6,7,8]:
        check(brush(k,"spike",.023,true),"player can brush palm/fingers "+str(k))
        check(not brush(k,"spike",.023,false),"AI unchanged")
        check(not brush(k,"spike",.055,true),"out of reach")
        check(not brush(k,"serve",.012,true),"serve unchanged")
    check(not brush(11,"spike",.015,true),"forearm unchanged")
    var p=Athlete.new()
    root.add_child(p)
    p.setup(3,false)
    for delta in [Vector3.UP*.24,Vector3.RIGHT*.32,Vector3.FORWARD*.29,Vector3.DOWN*.24]:
        var reference:=pose(p,delta,false)
        var adjusted:=pose(p,delta,true)
        print("Set offset ",delta,"  shoulder shift ",adjusted-reference)
        check(adjusted.distance_to(reference)>.009 and adjusted.distance_to(reference)<.12,"bounded shoulder adjustment")
    print("Palm reach failures: ",failures)
    quit(1 if failures else 0)
