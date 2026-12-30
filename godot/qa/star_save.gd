extends SceneTree
## Scope file writes to a fresh isolated APPDATA for this test.
const Game=preload("res://match.gd")
class BlockedGame extends Game:
    func _commit_config(_data:ConfigFile,_path:String,_backup:String)->bool:
        return false
func _initialize()->void:
    var directory:=OS.get_user_data_dir().replace("\\","/").to_lower()
    print("Test profile ",directory)
    if "/star32-save-test-" not in directory or FileAccess.file_exists(Game.TRAINING_SAVE) or FileAccess.file_exists(Game.PREVIOUS_STAR) or FileAccess.file_exists(Game.LEGACY_SAVE) or FileAccess.file_exists(Game.PROFILE):
        quit(2)
        return
    var g=Game.new()
    var before:=ConfigFile.new()
    assert(g.growth.adjust(9,0,1))
    g.growth.save_into(before)
    assert(before.save(Game.LEGACY_SAVE)==OK)
    var initial=Game.new()
    initial._restore()
    var copied:=Game.new()
    copied._restore()
    assert(copied.growth.level(9,0)==1 and copied.scout.tickets==20)
    # Place a real pre-migration profile alongside an older training save.
    var older:=ConfigFile.new()
    copied.scout._rng.seed=44
    for card in copied.scout.draw(10):
        assert(copied.growth.grant_card(card.shirt,card.points))
    copied.growth.save_into(older)
    copied.scout.save_into(older)
    older.set_value("scout","schema",1)
    older.erase_section_key("scout","worn")
    older.erase_section_key("scout","featured")
    for c in older.get_value("scout","history"):c.erase("banner")
    assert(older.save(Game.PREVIOUS_STAR)==OK)
    var migrated=Game.new()
    migrated._restore()
    assert(migrated.growth_unsaved and migrated.scout.history==copied.scout.history)
    assert(migrated.scout.total==10 and migrated.scout.tickets==10)
    copied.free()
    copied=migrated
    copied.scout._rng.seed=71891
    assert(copied.scout.select_feature(18))
    copied.phase="menu"
    copied.market.page="banner"
    var results:Array=copied.recruit(10)
    assert(results.size()==10)
    for i in 25:
        copied.scout.award("match",true,0)
    for i in 6:assert(copied.recruit(10).size()==10)
    var chosen:Dictionary=results[2]
    copied.jersey=chosen.shirt
    copied.gallery.demo=chosen.stars
    assert(copied.gallery.commit(copied))
    copied.preferences.values.camera=2
    copied.preferences.values.motion=2
    copied.preferences.values.guide=2
    copied.preferences.high_visibility=false
    copied._save()
    assert(not copied.profile_unsaved)
    initial.scout.select_feature(12)
    assert(not initial._save_training() and initial.writer.conflicts.has(Game.TRAINING_SAVE))
    var next=Game.new()
    next._restore()
    assert(next.scout.total==80 and next.scout.tickets==15 and next.scout.history==copied.scout.history)
    assert(next.scout.wearing(chosen.shirt)==chosen.stars and next.scout.featured==18)
    assert(next.preferences.values==copied.preferences.values and not next.preferences.high_visibility and next.action_tip)
    assert(next.scout.pity5==copied.scout.pity5 and next.scout.pity4==copied.scout.pity4 and next.scout.featured_due==copied.scout.featured_due)
    for n in Game.Roster.HOME:assert(next.growth.available(n)==copied.growth.available(n))
    var original:=ConfigFile.new()
    assert(original.load(Game.LEGACY_SAVE)==OK and original.encode_to_text()==before.encode_to_text())
    assert(original.load(Game.PREVIOUS_STAR)==OK and original.encode_to_text()==older.encode_to_text())
    var stale=Game.new()
    stale._restore()
    next.scout.select_feature(12)
    next.preferences.values.camera=1
    next._save()
    var reopened=Game.new()
    reopened._restore()
    assert(reopened.scout.featured==12 and reopened.scout.total==80)
    assert(reopened.preferences.values.camera==1)
    stale.phase="menu"
    stale.market.page="banner"
    assert(stale.recruit(10).is_empty())
    assert(stale.scout.total==80 and stale.scout.tickets==15 and stale.writer.conflicts.has(Game.TRAINING_SAVE))
    stale._save()
    assert(stale.profile_unsaved and stale.writer.conflicts.has(Game.PROFILE))
    var after=Game.new()
    after._restore()
    assert(after.preferences.values.camera==1 and after.scout.featured==12 and after.scout.tickets==15)
    var blocked=BlockedGame.new()
    blocked._restore()
    blocked.phase="menu"
    blocked.market.page="banner"
    assert(blocked.recruit(10).is_empty())
    assert(blocked.growth_write_failed and blocked.scout.history==next.scout.history and blocked.scout.tickets==15)
    for n in Game.Roster.HOME:assert(next.growth.available(n)==blocked.growth.available(n))
    blocked.human={"model":{"player_mesh":null}}
    blocked.jersey=chosen.shirt
    blocked.gallery.demo=0
    assert(not blocked.gallery.commit(blocked))
    assert(blocked.scout.wearing(chosen.shirt)==chosen.stars and blocked.gallery.demo==chosen.stars)
    var same_a=Game.new()
    var same_b=Game.new()
    for instance in [same_a,same_b]:
        instance._restore()
        instance.scout.award("match",true,0)
        instance.growth.award(9,"match",true,0)
    assert(same_a._save_training())
    assert(not same_b._save_training() and same_b.writer.conflicts.has(Game.TRAINING_SAVE))
    same_a.free()
    same_b.free()
    assert(before.save(Game.TRAINING_SAVE)==OK)
    var damaged=Game.new()
    damaged._restore()
    var recovery:String=damaged.growth_backup
    assert(recovery!="" and damaged._save_training())
    original.clear()
    assert(original.load(recovery)==OK and original.encode_to_text()==before.encode_to_text())
    var bad:=ConfigFile.new()
    assert(bad.load(Game.PROFILE)==OK)
    bad.set_value("score","matches","bad")
    bad.set_value("score","wins",6)
    bad.set_value("score","rush",11)
    bad.set_value("play","slow",[])
    bad.set_value("play","feed","wrong")
    bad.set_value("play","auto_look",355)
    bad.set_value("play","defense",{})
    bad.set_value("play","length",{})
    bad.set_value("club","label","unknown key")
    assert(bad.save(Game.PROFILE)==OK)
    var digest:=FileAccess.get_sha256(Game.PROFILE)
    var repair=Game.new()
    repair._restore()
    var prior:String=repair.profile_backup
    assert(repair.matches==6 and repair.wins==6 and repair.rush_best==11)
    assert(repair.match_length==5 and is_equal_approx(repair.motion_rate,.515))
    assert(prior!="" and repair.follow_ball and not repair.training_defense)
    repair._save()
    assert(FileAccess.get_sha256(prior)==digest)
    bad.clear()
    assert(bad.load(Game.PROFILE)==OK and bad.get_value("club","label")=="unknown key")
    assert(bad.get_value("score","rush")==11 and bad.get_value("score","wins")==6)
    for actor in [g,blocked,copied,next,damaged,stale,initial,reopened,after,repair]:actor.free()
    print("PASS stale writer protection / legacy and star31 / 80 receipts / banner and display / wear and recruit rollback / invalid backup")
    quit(0)
