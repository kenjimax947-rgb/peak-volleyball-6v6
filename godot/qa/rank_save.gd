extends "res://qa/fixture.gd"
## A fresh APPDATA sandbox only. Test the three editions with the same OS user.
const Ledger=preload("res://growth.gd")

func verify_team(ledger)->void:
    check(ledger.SHIRTS.size()==13 and ledger.STATS.size()==8,"full team and skills")
    for n in ledger.SHIRTS:
        for stat in ledger.STATS.size():
            check(ledger.level(n,stat)==99999,"initial rank "+str(n)+"/"+str(stat))
        check(ledger.player_level(n)==99999 and ledger.available(n)==999999 and ledger.spent(n)==799992,"level and reserves "+str(n))

func run()->void:
    var folder:=OS.get_user_data_dir().replace("\\","/").to_lower()
    if not "/.volley-tools/qa-profile-rank26-" in folder or FileAccess.file_exists(Game.PROFILE) or FileAccess.file_exists(Game.TRAINING_SAVE) or DirAccess.dir_exists_absolute(Game.BONUS_DIR) or DirAccess.dir_exists_absolute(Game.RANK_DIR):
        print("Refusing to use an existing or unisolated profile")
        g.free()
        quit(2)
        return
    var original:={}
    for extra in [false,true]:
        var old=Game.new()
        old.growth=Ledger.new(extra,false)
        old._restore()
        old.jersey=6 if extra else 9
        old.roster.select(old.jersey)
        old.match_length=25 if extra else 11
        old.matches=4 if extra else 8
        old.wins=2
        old.tour.cleared=1 if extra else 2
        old.sound_on=false
        check(old.growth.adjust(old.jersey,0,1) and old.growth.player_level(old.jersey)==2,"original ranks")
        check(not old.tour.unlocked(118),"legacy locked")
        old.growth_unsaved=true
        old._save()
        for path in [old.profile_path,old.training_path]:
            check(FileAccess.file_exists(path),"legacy files")
            original[path]=FileAccess.get_sha256(path)
        old.free()
    g.growth=Ledger.new(false,true)
    g._restore()
    verify_team(g.growth)
    check(g.tour.cleared==1 and g.tour.passed(0) and not g.tour.passed(1) and g.tour.stage==1,"carry over actual victories")
    check(g.jersey==6 and g.matches==4 and g.wins==2 and g.match_length==25 and not g.sound_on,"carry over points lineup, settings and results")
    check(g.growth_backup=="" and g.profile_backup=="","first profile valid")
    g.growth_unsaved=true
    g._save()
    check(not g.growth_write_failed and not g.profile_unsaved,"initial save")
    await setup()
    g.test_run=false
    tap(KEY_L)
    tap(KEY_END)
    tap(KEY_ENTER)
    check(g.tour.stage==118 and g.pause_panel=="","last stage via actual controls")
    var first=Game.new()
    first.growth=Ledger.new(false,true)
    first._restore()
    verify_team(first.growth)
    check(first.tour.stage==118 and first.tour.cleared==1,"save selection before starting")
    first.free()
    g.tour.finish(true)
    g.menu_action("shirt9")
    g.menu_action("upgrade")
    g.menu_action("add_2")
    check(g.growth.level(9,2)==100000 and g.growth.available(9)==999998,"continue training")
    g.menu_action("sub_2")
    verify_team(g.growth)
    g.menu_action("sub_7")
    check(g.growth.level(9,7)==99998 and g.growth.available(9)==1000000,"refund")
    g._save()
    g.test_run=true
    var restored=Game.new()
    restored.growth=Ledger.new(false,true)
    restored._restore()
    check(restored.tour.cleared==2 and restored.tour.passed(0) and restored.tour.passed(118) and not restored.tour.passed(1),"nonlinear wins stored")
    check(restored.growth.level(9,7)==99998 and restored.growth.available(9)==1000000 and restored.growth.level(7,7)==99999,"no forced resets")
    check(restored.jersey==9 and restored.tour.stage==118,"previous profile never imported twice")
    for path in original:check(FileAccess.get_sha256(path)==original[path],"unchanged "+path)
    restored.free()
    print("13 x 8 ranks, 999999 free points, last stage selected, 4 previous files unchanged.")
    await finish_fixture()
