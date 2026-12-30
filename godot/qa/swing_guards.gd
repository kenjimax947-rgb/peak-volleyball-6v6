extends SceneTree
## Isolate threshold, lifetime, and fallback rules that are hard to reach
## at a chosen instant with physical inputs. Play tests cover real motion.
var failed:=0
var checks:=0
func test(ok:bool,name:String)->void:
    checks+=1
    if not ok:
        failed+=1
        print("FAIL ",name)

func _initialize()->void:
    var plan=preload("res://match_plan.gd").new()
    var g:={"mode":"match","phase":"live","active":3,"ball":{"flight_id":8},
        "human":{"airborne":false},"cpu":{"receiver":3,"duty":"spike"}}
    plan.ready()
    plan.mouse(g,Vector2(.001,-.2))
    test(not plan.has_aim(g),"looking up preserves idle yaw guard")
    for i in 5:
        plan.mouse(g,Vector2(.006,0))
        plan.mouse(g,Vector2(-.006,0))
    test(not plan.has_aim(g),"noisy stick is not a decision")
    for i in 4:plan.mouse(g,Vector2(-.006,0))
    test(plan.has_aim(g),"steady horizontal input owns aim")
    g.ball.flight_id+=1
    plan.mouse(g,Vector2(-.003,0))
    test(not plan.has_aim(g),"old motion expires at hand contact")
    g.human.airborne=true
    plan.mouse(g,Vector2(.001,0))
    test(plan.has_aim(g),"airborne adjustment is immediate")
    plan.ready()
    test(not plan.has_aim(g),"rally ready clears direction")
    var book=preload("res://set_rhythm.gd").new()
    var b:={"team":0,"setter":1}
    g.merge({"learning":false,"networked":false,"autopilot":false,"touch_total":7,
        "athletes":[{},{"human":false}],"strike_log":[]})
    var hit:={"id":3,"move":"spike"}
    var block:={"id":9,"move":"block"}
    var dig:={"id":0,"move":"dig"}
    var feed:={"id":1,"move":"set"}
    g.strike_log=[hit,block,dig,feed,hit,block,dig]
    test(book.stalled(g,b),"two actual blocks received")
    g.touch_total=1
    test(not book.stalled(g,b),"never act on a previous rally")
    g.touch_total=7
    g.strike_log[1]={"id":6,"move":"dig"}
    test(not book.stalled(g,b),"a dig is not a block")
    g.strike_log[1]=block
    g.strike_log[0]={"id":4,"move":"tip"}
    test(not book.stalled(g,b),"do not charge a teammate's swing to this player")
    g.strike_log[0]=hit
    g.networked=true
    test(not book.stalled(g,b),"no online choices")
    g.networked=false
    g.athletes[1].human=true
    test(not book.stalled(g,b),"human setter owns play choice")
    print("Aim and rally boundaries checked ",checks," failures ",failed)
    quit(1 if failed else 0)
