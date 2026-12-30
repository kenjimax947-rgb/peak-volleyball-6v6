extends SceneTree
## In-memory profiles only. Exercise both modes against the same schools.
const Tour=preload("res://campus/tour.gd")
var failures:=0

func check(ok:bool,message:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",message)

func _initialize()->void:
    var c:=ConfigFile.new()
    var regular:=Tour.new()
    var count:=Tour.SCHOOLS.size()
    check(count==119 and not regular.open_all,"regular campaign by default")
    check(regular.select(0) and not regular.select(1),"regular lock")
    regular.finish(true)
    regular.save_into(c)
    check(not c.has_section_key("zhejiang","passed"),"regular schema unchanged")
    regular.restore(c)
    check(regular.stage==1 and regular.passed(0) and not regular.unlocked(2),"regular next school")
    var t:=Tour.new()
    t.open_all=true
    t.restore(ConfigFile.new())
    for i in count:
        check(t.select(i) and not t.passed(i),"select without winning "+str(i))
    check(t.cleared==0 and not t.select(-1) and not t.select(count) and t.stage==count-1,"bounds")
    t.restore(c)
    check(t.cleared==1 and t.stage==1 and t.passed(0),"sequential migration")
    t.select(count-1)
    t.finish(false)
    check(not t.first_win and t.cleared==1,"loss on last stage")
    t.finish(true)
    check(t.first_win and t.cleared==2 and not t.passed(1),"out-of-order first win")
    t.finish(true)
    check(not t.first_win and t.cleared==2,"repeated win")
    t.select(42)
    t.browse(17)
    t.save_into(c)
    var restored:=Tour.new()
    restored.open_all=true
    var copy:=ConfigFile.new()
    check(copy.parse(c.encode_to_text())==OK,"config round trip")
    restored.restore(copy)
    check(restored.cursor==42 and restored.stage==42 and restored.frontier()==42,"selection survives preview")
    check(restored.passed(0) and restored.passed(count-1) and not restored.passed(1),"sparse wins")
    t.select(5)
    t.finish(true)
    t.save_into(copy)
    restored.finish(true)
    restored.save_into(copy)
    check(restored.cleared==4 and restored.passed(5) and restored.passed(42),"merge concurrent wins")
    for i in count:
        restored.select(i)
        restored.finish(true)
    restored.save_into(copy)
    restored.restore(copy)
    check(restored.cleared==count and restored.stage==count-1,"all schools completed")
    copy.set_value("zhejiang","selected",count)
    copy.set_value("zhejiang","passed",[4,4,-1,count,"5"])
    restored.restore(copy)
    check(restored.cleared==1 and restored.passed(4) and restored.unlocked(restored.stage),"invalid indices ignored")
    print("Open tour: ",count," selectable schools. Failures: ",failures)
    quit(1 if failures else 0)
