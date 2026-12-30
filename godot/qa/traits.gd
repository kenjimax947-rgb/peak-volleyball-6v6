extends SceneTree
## Compare all members in the same standing pose, jump and imperfect pass.
const Athlete=preload("res://athlete.gd")
const Roster=preload("res://roster.gd")
const Touch=preload("res://touch.gd")
var failures:=0

func _initialize()->void:
    call_deferred("run")

func check(ok:bool,message:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",message)

func run()->void:
    var p=Athlete.new()
    root.add_child(p)
    p.setup(0,false)
    var measurements:=[]
    for id in Roster.PLAYERS.size():
        p.outfit(id)
        p.reset_at(Vector3.ZERO)
        check(p.number()==Roster.number(id) and p.shirt_id==Roster.role_id(id) and p.model.id==id,"identity %d"%id)
        p.model.sample("block",0.)
        p._bones()
        var hand:float=p.joints_now[7].y
        p.reach=Vector3(.22,0.,-.05)
        p.swing=.04
        var touch:=Touch.quality(p,{"kind":"dig","part":8})
        var shot:=Touch.shot(Vector3.FORWARD,-.17,"",Vector3.DOWN,Vector3.ZERO,{},.9,0.,1.,p.power_factor())
        check(p.jump(true),"can jump %d"%id)
        measurements.append([hand,shot[0].length(),p.run_pace(),p.jump_power,touch])
    for i in measurements.size():
        for j in i:
            for k in 5:
                var diff:int=Roster.PLAYERS[i][k+2]-Roster.PLAYERS[j][k+2]
                if diff!=0:check(diff*(measurements[i][k]-measurements[j][k])>0.,"trait %d members %d and %d"%[k,i,j])
    print("Checked %d athletes, failures %d"%[measurements.size(),failures])
    quit(int(failures>0))
