extends "res://qa/fixture.gd"
## Exercise both ledgers under one isolated OS user. This fixture will
## neither read nor save a regular player's training or lineup files.
const Ledger=preload("res://growth.gd")
func verify_all(ledger,amount:int)->void:
    for n in ledger.SHIRTS:
        check(ledger.available(n)==amount and ledger.spent(n)==0,"fresh points for #"+str(n))

func run()->void:
    var folder:=OS.get_user_data_dir().replace("\\","/").to_lower()
    if not "/.volley-tools/qa-profile-extra25-" in folder or FileAccess.file_exists(Game.PROFILE) or FileAccess.file_exists(Game.TRAINING_SAVE) or DirAccess.dir_exists_absolute(Game.BONUS_DIR):
        print("Refusing to use an existing or unisolated profile")
        g.free()
        quit(2)
        return
    await setup()
    verify_all(g.growth,3)
    check(not g.growth.bonus_edition,"normal build remains standard")
    g.menu_action("shirt9")
    g.menu_action("upgrade")
    g.tour.cleared=8
    g.matches=4
    g.test_run=false
    g.menu_action("add_0")
    g._save()
    var hash1:=FileAccess.get_sha256(Game.TRAINING_SAVE)
    var hash2:=FileAccess.get_sha256(Game.PROFILE)
    var regular=g.growth
    var extra=Game.new()
    extra.growth=Ledger.new(true)
    extra._restore()
    verify_all(extra.growth,999999)
    check(extra.matches==0 and extra.tour.cleared==0 and extra.training_path!=Game.TRAINING_SAVE and extra.profile_path!=Game.PROFILE,"unshared tour and scores")
    extra.growth_unsaved=true
    extra._save()
    check(not extra.growth_write_failed and not extra.profile_unsaved and FileAccess.file_exists(extra.training_path),"separate storage")
    g.growth=extra.growth
    extra.free()
    g.matches=0
    g.tour.cleared=0
    g.stat_focus=2
    tap(KEY_ENTER)
    check(g.growth.available(9)==999998 and g.growth.level(9,2)==1,"one point per press")
    tap(KEY_MINUS)
    verify_all(g.growth,999999)
    key(KEY_ENTER,true)
    for i in 74:await process_frame
    key(KEY_ENTER,false)
    await process_frame
    await process_frame
    var held_levels:int=g.growth.level(9,2)
    check(held_levels>1 and held_levels<=75 and g.growth.available(9)==999999-held_levels,"gradual long press")
    for i in 12:await process_frame
    check(held_levels==g.growth.level(9,2),"release stops immediately")
    g.menu_action("shirt17")
    g.menu_action("add_0")
    check(g.growth.available(17)==999998 and g.growth.available(9)==999999-held_levels,"each player's own balance")
    g.test_run=true
    var copy=Game.new()
    copy.growth=Ledger.new(true)
    copy._restore()
    check(copy.growth.level(9,2)==held_levels and copy.growth.level(17,0)==1 and copy.jersey==17,"spending and selection survive relaunch")
    check(copy.growth.award(17,"match",true,0)==2 and copy.growth.available(17)==1000000,"training past one million total")
    check(not copy.growth.adjust(17,0,1000),"no batch spending")
    check(copy.growth_backup=="" and copy.profile_backup=="","valid extra saves")
    copy.free()
    check(FileAccess.get_sha256(Game.TRAINING_SAVE)==hash1 and FileAccess.get_sha256(Game.PROFILE)==hash2,"normal files byte-identical")
    var default_save=Game.new()
    default_save._restore()
    check(default_save.growth.available(9)==2 and default_save.growth.level(9,0)==1 and default_save.matches==4,"normal files reload")
    default_save.free()
    print("Ledgers 13 x 999999 and 13 x 3. Pressed ",held_levels," ranks, regular profile untouched.")
    g.growth=regular
    await finish_fixture()
