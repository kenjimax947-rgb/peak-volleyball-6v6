extends SceneTree
## Headless event-order and coordinate checks, independent of a saved game.
const Report=preload("res://ui/attack_report.gd")
var report=Report.new()
var g:={"active":0,"mode":"spike","learning":false,"phase":"live","attempts":0,
    "last_miss":"","last_kind":"spike","last_touch":0,"last_was_net":false,
    "outcome":"扣球得分","success_this_point":true,"last_floor":Vector3.INF}
var failures:=0

func check(ok:bool,why:String)->void:
    if not ok:
        print("FAIL ",why)
        failures+=1

func shot(timing:String="",take:String="spike")->void:
    g.phase="live"
    g.last_touch=0
    g.last_kind="tip" if take=="tip" else "spike"
    g.last_miss=""
    report.touch(g,{"id":0,"move":g.last_kind,"timing":timing,"take":take,
        "at":Vector3(1.,3.11,.4),"v":Vector3(0.,-15.,-20.)})

func point(pos:Vector3,success:=true,outcome:="扣球得分",last:Dictionary={})->void:
    g.phase="dead"
    g.attempts+=1
    g.outcome=outcome
    g.success_this_point=success
    g.last_floor=pos
    report.point(g,last)
    report.point(g)
    check(report.rows.size()==g.attempts,"exactly one row for a single point")

func _initialize()->void:
    report.reset()
    shot("抢点平打")
    point(Vector3(-4.5,0,-9))
    shot("高点压腕","power")
    point(Vector3(4.5,0,-3))
    shot("收力轻打","round")
    report.touch(g,{"id":7,"move":"block","at":Vector3(-1.,2.6,.12)})
    g.last_touch=7
    g.last_kind="block"
    point(Vector3(.5,0,-1.5),true,"球落本方")
    shot("","tip")
    g.last_touch=6
    g.last_kind="dig"
    point(Vector3.INF,false,"对方救起",{"id":6,"move":"dig","at":Vector3(2.,.5,-4.8)})
    report.touch(g,{"id":6,"move":"dig"})
    shot("","cut")
    point(Vector3(-5.,0,-4.5),false,"出界")
    shot("","power")
    g.last_touch=7
    g.last_kind="block"
    point(Vector3(4.7,0,-7.),true,"出界")
    shot()
    report.touch(g,{"id":8,"move":"block"})
    g.last_touch=8
    g.last_kind="block"
    point(Vector3(.5,0,4.),false,"拦网得分")
    g.last_miss="手掌没碰到球"
    g.last_touch=-1
    g.last_kind=""
    point(Vector3(-1.,0,-1.),false,"球落本方")
    check(report._marks.size()==4,"two own landings and two recorded defenses")
    check(report.rows[2].defense==Vector3(-1.,2.6,.12),"touch before whistle")
    check(report.rows[3].defense==Vector3(2.,.5,-4.8),"whistle before dig event")
    check(report._marks[0].spot.is_equal_approx(Report.COURT.position),"left back corner")
    check(report._marks[1].spot.is_equal_approx(Report.COURT.end-Vector2(0,120)),"right attack line")
    var labels:=["抢点平打","高点压腕","收力轻打","探手轻吊","切腕变线","高点重扣","常规扣球",""]
    var results:=["直接得分","直接得分","打手得分","对方救起","出界","打手出界","被拦回","挥空"]
    for i in report.rows.size():
        var row:Dictionary=report.rows[i]
        check(row.get("label","")==labels[i],"attack label %d"%i)
        check(row.result==results[i],"attack result %d"%i)
        check(row.floor.is_finite()==(i<2),"depth withheld on non-direct hit %d"%i)
        if i<7:check(is_equal_approx(row.speed,90.) and is_equal_approx(row.height,3.11),"real velocity and height")
        else:check(not row.has("speed"),"no speed on missed swing")
    for spot in [Vector3(-4.5,0,-9),Vector3(4.5,0,0),Vector3(.0,0,-3.)]:
        g.attempts=0
        report.reset()
        for i in 8:
            shot()
            point(spot)
        check(report._marks.size()==8,"all numbers visible under repeated impacts")
        for m in report._marks:
            check(Report.COURT.grow(-15.).has_point(m.pos),"badges stay in bounds")
            for n in report._marks:
                if m.index!=n.index:check(m.pos.distance_to(n.pos)>34.,"badges do not overlap")
    report.reset()
    g.mode="match"
    shot()
    report.point(g)
    check(report.rows.is_empty() and report._marks.is_empty(),"no data retained across reset or other modes")
    print("Failures: ",failures)
    quit(int(failures>0))
