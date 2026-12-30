extends SceneTree
## Multi-banner accounting and migration use the same ConfigFile encoding as
## a real save, without writing anything to the user's directory.
const Scout=preload("res://scout.gd")
var failures:=0
func check(ok:bool,label:String)->void:
    if ok:return
    if failures<8:print("FAIL ",label)
    failures+=1

func _initialize()->void:
    var s=Scout.new()
    s.tickets=40960
    s._rng.seed=7822475
    var due:=false
    var fives:=0
    var missed:=0
    var confirmed:=0
    var info:={}
    for i in 4000:
        var n:int=s.BANNERS[i%3]
        check(s.select_feature(n) and not s.select_feature(6) and s.featured==n,"selected banner")
        for card in s.draw(10):
            check(card.banner==n,"recorded correct banner")
            if card.fresh:check(s.wear(card.shirt,card.stars) and s.wearing(card.shirt)==card.stars,"fresh jersey can be worn")
            if card.stars==5:
                if due:
                    check(card.shirt==n,"guarantee follows current banner")
                    confirmed+=1
                else:
                    fives+=1
                    if card.shirt!=n:missed+=1
                due=card.shirt!=n
                info[n]=int(info.get(n,0))+1
        if i%7==0:
            var cfg:=ConfigFile.new()
            s.save_into(cfg)
            var copy=Scout.new()
            var reload_cfg:=ConfigFile.new()
            check(reload_cfg.parse(cfg.encode_to_text())==OK,"profile decode")
            check(copy.restore(reload_cfg),"profile restore")
            check(copy.pity5==s.pity5 and copy.pity4==s.pity4 and copy.featured_due==due and copy.featured==n,"pity reconstructed")
            check(copy.history==s.history and copy._worn==s._worn,"look and history survive reload")
    check(info.size()==3 and s.total==40000 and s.tickets==960 and confirmed>=missed-1,"campaign accounting")
    var prior=Scout.new()
    check(not prior.wear(9,3) and not prior.wear(99,0) and not prior.wear(18,1),"unowned and unknown cannot equip")
    prior._rng.seed=137
    prior.tickets=180
    for i in 14:prior.draw(10)
    var legacy:=ConfigFile.new()
    prior.save_into(legacy)
    legacy.set_value("scout","schema",1)
    legacy.erase_section_key("scout","worn")
    legacy.erase_section_key("scout","featured")
    for card in legacy.get_value("scout","history"):card.erase("banner")
    var before:=legacy.encode_to_text()
    var migrated=Scout.new()
    check(migrated.restore(legacy) and legacy.encode_to_text()==before,"migrates 3.1 without mutating it")
    check(migrated.pity5==prior.pity5 and migrated.pity4==prior.pity4 and migrated.featured_due==prior.featured_due,"3.1 guarantee kept")
    check(migrated.total==140 and migrated.tickets==40 and migrated.history==prior.history,"3.1 balance and history kept")
    var config:=ConfigFile.new()
    for pair in [["worn",{9:2}],["featured",15],["worn",{"9":5}],["worn",{1:false}],["featured","12"]]:
        prior.save_into(config)
        config.set_value("scout",pair[0],pair[1])
        check(not s.restore(config) and s.total==40000,"invalid data rejected atomically")
    prior.save_into(config)
    config.get_value("scout","history")[2].banner=11
    check(not s.restore(config) and s.total==40000,"invalid event data")
    print("Multi-event 40000 draws, five-star totals ",info,", non-guaranteed losses ",missed," / ",fives,", guarantees delivered ",confirmed)
    print("Failures: ",failures)
    quit(int(failures!=0))
