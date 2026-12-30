extends SceneTree
const Growth=preload("res://growth.gd")
var failures:=0

func check(ok:bool,why:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",why)

func _initialize()->void:
    var g:=Growth.new()
    check(Growth.SHIRTS.size()==13,"all starters, substitutes and libero")
    check(Growth.STATS.size()==8,"eight skills")
    for n in Growth.SHIRTS:
        check(g.available(n)==3 and g.spent(n)==0,"fresh shirt "+str(n))
    check(not g.adjust(0,0,1) and g.award(0,"match",true,0)==0,"unknown shirt")
    check(not g.adjust(9,-1,1) and not g.adjust(9,8,1),"invalid index")
    for delta in [-5,-2,-1,0,2,5]:
        check(not g.adjust(9,0,delta),"one step only")
    for i in 3:check(g.adjust(9,0,1),"spend")
    check(not g.adjust(9,1,1) and g.spent(9)==3,"no overdraft")
    check(g.adjust(9,0,-1) and g.adjust(9,1,1) and g.level(9,0)==2,"redistribute")
    check(g.award(9,"match",true,0)==2 and g.award(9,"match",false,0)==1,"win and loss")
    for mode in ["spike","receive","set","block","dive","rush"]:
        check(g.award(9,mode,true,0)==0 and g.award(9,mode,false,8)==1,"drill "+mode)
    for mode in ["learn_pass","learn_serve","tutorial","unknown"]:
        check(g.award(9,mode,true,8)==0,"no award "+mode)
    check(g.available(9)==9 and g.available(18)==3,"independent budgets")
    for i in 4000:check(g.award(18,"match",true,0)==2,"continues earning")
    for stat in 8:
        for i in 1000:check(g.adjust(18,stat,1),"rank above old limits")
        check(g.level(18,stat)==1000,"level 1000")
    check(g.spent(18)==8000 and g.available(18)==3,"unlimited per-jersey budget")
    check(g.adjust(18,0,-1) and g.available(18)==4 and not g.adjust(18,0,-5),"single refund")
    check(g.award(18,"match",true,0)==2 and g.available(18)==6,"continue earning past 8000")
    check(Growth.effect(2,0)=="0.84 米" and Growth.effect(2,1)=="0.86 米","small first jump step")
    for rank in [0,1,5,19,20,99,100,159,160,240,1000,10000,1000000]:
        var step:=Growth.jump_height(rank+1)-Growth.jump_height(rank)
        check(step>0. and step<=.020001,"jump grows without a hard stop "+str(rank))
        if rank<=160:check(absf(Growth.jump_height(rank)-.84-.02*rank)<.00001,"steady small increments")
        if rank>160:check(step<.02,"tail is slower")
        for i in 8:
            if i!=2:
                var now:=absf(Growth.bonus(i,rank))
                var later:=absf(Growth.bonus(i,rank+1))
                check(later>now and later-now<.020001,"stat %d still improves at %d"%[i,rank])
            check(Growth.effect(i,rank)!="" and Growth.note(i)!="","description")
    var c:=ConfigFile.new()
    c.set_value("score","wins",10)
    var restored:=Growth.new()
    c.set_value("growth","total_9",20)
    c.set_value("growth","levels_9",[5,5,5,5])
    check(restored.restore(c),"missing old bench is valid")
    check(restored.spent(9)==20 and restored.available(9)==0 and restored.level(9,2)==5 and restored.level(9,4)==0,"keep every legacy point")
    check(restored.award(9,"match",false,0)==1 and restored.adjust(9,2,1) and restored.level(9,2)==6,"legacy max can progress")
    c.set_value("growth","total_12",3)
    c.set_value("growth","levels_12",[4,0,0,0])
    check(not restored.restore(c) and restored.spent(12)==0 and restored.available(12)==3,"refund invalid old row")
    g.save_into(c)
    g.adjust(9,0,-1)
    var data:=ConfigFile.new()
    check(data.parse(c.encode_to_text())==OK and data.get_value("score","wins")==10,"keep score")
    check(restored.restore(data) and restored.available(9)==9 and restored.level(9,0)==2 and restored.spent(18)==7999,"round trip")
    restored.adjust(9,1,-1)
    restored.restore(data)
    check(restored.level(9,1)==1,"no shared arrays")
    for bad in ["x",{},[0],[-1,2,1,0,0,0,0,0],[0,0,0,"",0,0,0,0],[12,1,0,0,0,0,0,0],[1,9223372036854775807,0,0,0,0,0,0]]:
        data.set_value("growth","levels_9",bad)
        check(not restored.restore(data),"flag damaged row")
        check(restored.available(9)==12 and restored.spent(9)==0 and restored.spent(18)==7999,"refund invalid allocation")
    for bad in [true,2,-1,99.0,"18",{}]:
        data.set_value("growth","total_9",bad)
        check(not restored.restore(data) and restored.available(9)==3,"invalid total")
    data.set_value("growth","total_9",1000003)
    data.set_value("growth","levels_9",[0,0,1000000,0,0,0,0,0])
    check(restored.restore(data) and restored.adjust(9,2,1) and restored.level(9,2)==1000001,"million ranks still writable")
    print("Eight skills past 1,000, one more point at Lv.1,000,000. Growth failures: ",failures)
    quit(int(failures>0))
