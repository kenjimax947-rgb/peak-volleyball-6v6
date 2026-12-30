extends SceneTree
const Scout=preload("res://scout.gd")
const Roster=preload("res://roster.gd")
var failures:=0

func check(ok:bool,label:String)->void:
    if not ok:
        if failures<10:print("FAIL ",label)
        failures+=1

func _initialize()->void:
    var s:=Scout.new()
    var c:=ConfigFile.new()
    c.set_value("score","wins",12)
    check(s.restore(c) and s.tickets==20 and s.total==0,"legacy save")
    check(s.award("match",true,0)==3 and s.award("match",false,0)==1,"match rewards")
    for mode in ["spike","receive","set","block","dive","rush"]:
        check(s.award(mode,true,0)==0 and s.award(mode,false,1)==1,"drills")
    check(s.award("tutorial",true,1)==0 and s.tickets==30,"no tutorial rewards")
    for i in [-1,0,2,11,30]:check(s.draw(i).is_empty(),"invalid draw")
    check(s.tickets==30 and s.total==0 and s.history.is_empty(),"no invalid debit")
    s.tickets=1
    check(s.draw(10).is_empty() and s.tickets==1,"insufficient tickets")
    s.pity4=9
    s.pity5=49
    s.featured_due=true
    var gold:Dictionary=s.draw(1)[0]
    check(gold.shirt==9 and gold.stars==5 and gold.fresh and gold.points==8,"both guarantees")
    check(not s.featured_due and s.pity4==0 and s.pity5==0 and s.draw(1).is_empty(),"reset both")
    s.tickets=1
    s.featured_due=true
    s.pity5=49
    check(s.draw(1)[0].points==12 and s.copies(9,5)==2,"duplicate")
    s=Scout.new()
    var singles:=Scout.new()
    s._rng.seed=20261228
    singles._rng.seed=20261228
    s.tickets=20000
    singles.tickets=s.tickets
    var seen:={}
    var last4:=0
    var last5:=0
    var due:=false
    var n:=0
    var lost:=0
    for batch in 2000:
        var cards:=s.draw(10)
        check(cards.size()==10,"batch size")
        for card in cards:
            check(card==singles.draw(1)[0],"same as ten singles")
            n+=1
            var key:int=card.shirt*10+card.stars
            check(card.shirt in Roster.HOME and card.stars in [3,4,5],"valid card")
            check(card.fresh==(not seen.has(key)),"fresh flag")
            check(card.points==([1,3,8] if card.fresh else [2,5,12])[card.stars-3],"points")
            seen[key]=seen.get(key,0)+1
            if card.stars==5:
                check(not due or card.shirt==9,"guaranteed featured")
                due=card.shirt!=9
                if due:lost+=1
                last5=n
            if card.stars>=4:last4=n
            check(n-last4<10 and n-last5<50,"hard pity")
        check(cards[9]==s.history[0] and s.history.size()==mini(n,50),"recent first")
        check(s.total==n and s.tickets==20000-n,"ticket debit")
        if batch%41==0:
            s.save_into(c)
            var data:=ConfigFile.new()
            check(data.parse(c.encode_to_text())==OK and data.get_value("score","wins")==12,"other data")
            var loaded:=Scout.new()
            check(loaded.restore(data) and loaded.history==s.history and loaded.total==n and loaded.tickets==s.tickets,"save round trip")
            check(loaded.pity4==n-last4 and loaded.pity5==n-last5 and loaded.featured_due==due,"saved pity")
            for shirt in Roster.HOME:
                for stars in [3,4,5]:check(loaded.copies(shirt,stars)==seen.get(shirt*10+stars,0),"saved collection")
    check(lost>0 and seen.size()==39,"all cards obtainable")
    var bad_rows:=[["schema",1.0],["total",-5],["tickets",false],["history",[{}]],["counts",{92:20000}],["counts",{95:9223372036854775807}]]
    for row in bad_rows:
        s.save_into(c)
        c.set_value("scout",row[0],row[1])
        check(not singles.restore(c) and singles.total==n and singles.tickets==0,"atomic recovery")
    for field in ["shirt","stars","fresh","points"]:
        s.save_into(c)
        var damaged:Array=c.get_value("scout","history")
        damaged[0][field]="bad"
        check(not singles.restore(c) and singles.history==s.history,"damaged history "+field)
    print("Scout draws: ",n,", unique cards: ",seen.size(),", missed featured: ",lost,", failures: ",failures)
    quit(int(failures>0))
