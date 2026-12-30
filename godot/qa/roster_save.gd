extends SceneTree
## Write to a fresh isolated test profile only.
const Game=preload("res://match.gd")
const Roster=preload("res://roster.gd")
const OLD_PROFILE="user://volleyball_smash.cfg"
const OLD_POINTS="user://training_smash.cfg"
var failures:=0

func check(ok:bool,msg:String)->void:
    if not ok:
        print("FAIL ",msg)
        failures+=1

func _initialize()->void:
    var dir:=OS.get_user_data_dir().replace("\\","/").to_lower()
    if "/.volley-tools/qa-profile-" not in dir or [OLD_PROFILE,OLD_POINTS,Game.SKY_TRAINING,Game.PREVIOUS_TRAINING,Game.PROFILE,Game.TRAINING_SAVE].any(FileAccess.file_exists):
        print("Use a fresh test profile")
        quit(2)
        return
    var old:=ConfigFile.new()
    old.set_value("play","jersey",12)
    old.set_value("score","wins",7)
    check(old.save(OLD_PROFILE)==OK,"old profile")
    old.clear()
    old.set_value("growth","total_12",10)
    old.set_value("growth","levels_12",[2,0,1,4])
    check(old.save(OLD_POINTS)==OK,"old levels")
    var before:=[FileAccess.get_sha256(OLD_PROFILE),FileAccess.get_sha256(OLD_POINTS)]
    var g=Game.new()
    g._restore()
    check(g.jersey==12 and g.wins==7 and g.growth.available(12)==3,"migrate previous edition")
    g.jersey=1
    for i in 6:
        var n:=Roster.number(i+14)
        g.roster.select(n)
        g.growth.adjust(n,i%4,1)
    g.growth_unsaved=true
    g._save()
    g.free()
    check(before==[FileAccess.get_sha256(OLD_PROFILE),FileAccess.get_sha256(OLD_POINTS)],"old files unchanged")
    g=Game.new()
    g._restore()
    check(g.jersey==1 and g.wins==7 and g.growth.level(12,3)==4 and g.growth.level(1,3)==0,"selected and migrated levels")
    for i in 6:
        var n:=Roster.number(i+14)
        check(g.roster.starters[i]==i+14 and g.growth.level(n,i%4)==1,"bench slot %d"%i)
    old.clear()
    old.set_value("play","starting_six",[18,17,"5",17,{},-1])
    g.roster.restore(old)
    check(g.roster.starters.slice(0,6)==[0,1,2,17,4,5],"reject duplicate, libero and invalid starters")
    g.free()
    old.clear()
    old.set_value("unknown","preserve",987)
    check(old.save(Game.TRAINING_SAVE)==OK and old.save(Game.PROFILE)==OK,"unsupported saves")
    var hash0:=FileAccess.get_sha256(Game.PROFILE)
    g=Game.new()
    g._restore()
    var paths:=[g.growth_backup,g.profile_backup]
    check(g.wins==7 and g.growth.level(12,3)==4,"recover from previous edition")
    g._save()
    for path in paths:
        check(path!="" and FileAccess.get_sha256(path)==hash0,"original files recoverable")
    g.free()
    print("Roster persistence failures: ",failures)
    quit(int(failures>0))
